import SwiftUI
import AppKit
import StageCore

// The reel maker's timeline (RM4, D-0065): under the stage in Edit, a row per actor in the scene's actor order (then
// any offstage voice), a bar per action from its start to its end on the play head's clock, and the time ruler that
// moves the play head (the stage draws the scene there through the same `image(scene:t:)` as ever). A bar is dragged
// to change when its action starts (the wait before it changes, or one is put in), and its end is dragged to change
// how long it lasts (its `seconds`). The row's + menu adds an action at the play head. The bars' times are the
// player's own (ReelDraft.timeline reads them from the segments the frame is drawn from). Nothing here is ever drawn
// into a picture that is saved, played or exported.

extension ReelMakerModel {
    /// The chosen scene's timeline. While a check is catching up, the last one made for a checked draft is kept (the
    /// bars are then older than the text, so they can't be dragged).
    var sceneTimeline: SceneTimeline {
        guard let d = draft else { return .empty }
        if checking, let c = timelineCache, c.scene == selection { return c.timeline }
        let key = ObjectIdentifier(reel ?? NSNull())
        if let c = timelineCache, c.scene == selection, c.reel == key, c.revision == draftRevision { return c.timeline }
        let tl = d.timeline(selection, reel: reel, drawn: drawn(selection))
        timelineCache = (selection, key, draftRevision, tl)
        return tl
    }

    /// The places in `actions` of the chosen scene that a problem from the check names.
    var problemActions: Set<Int> {
        guard let d = draft else { return [] }
        var out = Set<Int>()
        for line in problems {
            if let hit = d.actor(forProblem: line), hit.scene == selection, let k = hit.action { out.insert(k) }
        }
        return out
    }

    /// Chooses bar b of `row`: its actor (none for an offstage voice) and its action.
    func chooseBar(_ row: TimelineRow, _ b: Int) {
        commitText()
        guard row.bars.indices.contains(b) else { return }
        if row.kind != .voice { actor = row.name } else { actor = nil; piece = nil }
        bar = row.bars[b].index
        syncPieceText()
        stageNote = nil
    }

    /// One edit from the timeline: done (chosen again, as `choose` names it), unchanged, or refused with a beep and
    /// the line under the stage.
    private func timelineEdit(_ name: String, row: TimelineRow, _ change: (inout ReelDraft) -> ReelDraft.TimelineEdit, choose: Int?) {
        commitText()
        guard mode == .edit, var d = draft else { return }
        guard !checking else {
            NSSound.beep()
            stageNote = "The timeline is catching up with the last change; try again in a moment."
            return
        }
        switch change(&d) {
        case .done:
            document?.apply(d, name, piece: row.kind == .voice ? .keep : .actor(row.name))
            bar = choose
            stageNote = nil
        case .unchanged: break
        case .refused(let line):
            NSSound.beep()
            stageNote = line
        }
    }

    /// A bar's end dragged: its action lasts `length` seconds.
    func resizeBar(_ row: TimelineRow, _ b: Int, to length: Double) {
        guard row.bars.indices.contains(b) else { return }
        let bar = row.bars[b]
        let gone = bar.isWait && bar.isPlainWait && ReelDraft.snap(length) <= 1e-9
        timelineEdit(bar.isWait ? "Change Wait" : "Change Length", row: row, { $0.resizeBar(self.selection, row: row, bar: b, to: length) },
                     choose: gone ? nil : bar.index)
    }

    /// A bar dragged: its action starts at `start`.
    func moveBar(_ row: TimelineRow, _ b: Int, to start: Double) {
        guard row.bars.indices.contains(b) else { return }
        let bar = row.bars[b]
        // where it lands in the list: after a new wait, or one earlier when the wait before it is taken out
        var at = bar.index
        if b > 0, row.bars[b - 1].isWait, row.bars[b - 1].kept {
            let p = row.bars[b - 1]
            if p.isPlainWait && p.length + ReelDraft.snap(start - bar.t0) <= 1e-9 { at -= 1 }
        } else { at += 1 }
        timelineEdit("Move Action", row: row, { $0.moveBar(self.selection, row: row, bar: b, to: start) }, choose: at)
    }

    /// An action with nothing to click for, put in at the play head.
    func addTimed(_ row: TimelineRow, _ verb: String, _ fields: [(String, ReelSource.Value)] = []) {
        commitText()
        guard mode == .edit, var d = draft else { return }
        guard !checking else { NSSound.beep(); return }
        guard let k = d.addAction(selection, row: row, at: playHead, verb: verb, fields, lead: sceneTimeline.lead) else { NSSound.beep(); return }
        document?.apply(d, "Add \(verb.capitalized)", piece: .actor(row.name))
        bar = k
        stageNote = nil
    }

    /// An action that needs a place: Go to turns on for it, and the next click on the stage puts it in at the play head.
    func startTimedGoTo(_ row: TimelineRow, _ verb: String) {
        commitText()
        guard mode == .edit else { return }
        actor = row.name
        syncPieceText()
        goTo = GoTo(insert: TimedAdd(verb: verb, at: playHead, row: row))
        let what: String
        switch verb {
        case "sit": what = "a seat"
        case "drive", "park": what = "the road"
        case "alight": what = "the ground where they get out to"
        case "coast": what = "the slope"
        default: what = "where they go"
        }
        stageNote = "Click \(what) for the \(verb) at \(String(format: "%.1f", playHead)) s. Esc stops."
    }

    /// The click for an action from the add menu: its target, then the action, at the time the menu gave.
    func timedGoTo(at u: CGPoint, _ add: TimedAdd, layout l: StageLayout) {
        guard let n = actor, let a = chosenActor, var d = draft else { return }
        let w = l.world(unit: u)
        let half = Double(width(of: a) / 2)
        let target: ReelDraft.GoToTarget
        switch add.verb {
        case "sit":
            guard case .piece(let k)? = l.goToTarget(w, actor: n, vehicle: false, slop: l.viewBox.width / 300) else {
                NSSound.beep()
                stageNote = "Click a seat for the sit, or press Esc."
                return
            }
            target = .seat(k)
        case "coast":
            guard let k = l.slopePiece(w, slop: l.viewBox.width / 300) else {
                NSSound.beep()
                stageNote = "Click a slope for the coast, or press Esc."
                return
            }
            target = .slope(k)
        case "drive", "park": target = .road(x: Double(w.x) - half)
        case "fly": target = .ground(x: Double(w.x) - half, y: Double(w.y))
        default: target = .ground(x: Double(w.x) - half, y: Double(StageBands.place(frame: sceneFrame, y: w.y)))
        }
        guard let k = d.addAction(selection, row: add.row, at: add.at, verb: add.verb, target: target, lead: sceneTimeline.lead) else {
            NSSound.beep()
            return
        }
        document?.apply(d, "Add \(add.verb.capitalized)", piece: .actor(n))
        goTo = nil
        bar = k
        stageNote = nil
    }

    /// Delete with a bar chosen: its action goes; later ones follow.
    func deleteBar() {
        commitText()
        guard mode == .edit, let k = bar, var d = draft, d.removeAction(selection, k) else { return }
        document?.apply(d, "Delete Action", piece: .keep)
        bar = nil
    }

    /// One field of the chosen bar's action, from the inspector (nil removes it).
    func setBarField(_ key: String, _ v: ReelSource.Value?, _ name: String) {
        guard let k = bar else { return }
        setActionField(k, key, v, name)
    }

    /// One field of action k of the chosen scene (nil removes it); the chosen bar stays chosen.
    func setActionField(_ k: Int, _ key: String, _ v: ReelSource.Value?, _ name: String) {
        commitText()
        let keep = bar
        guard mode == .edit, var d = draft, d.setAction(selection, k, key, v) else { return }
        document?.apply(d, name, piece: .keep)
        bar = keep
    }

    /// A change to the chosen coast bar's riders, ends or to (RM5b): one edit, undoable; the bar stays chosen.
    func editCoast(_ name: String, _ change: (inout ReelDraft, Int) -> Bool) {
        commitText()
        let keep = bar
        guard mode == .edit, let k = bar, var d = draft, change(&d, k) else { return }
        document?.apply(d, name, piece: .keep)
        bar = keep
    }

    /// The people of the chosen scene who can ride a coast, in the order the scene lists them.
    var coastPeople: [String] {
        sceneActors.filter { isPerson($0) && !isVehicle($0) && !isAnimal($0) }.map(\.name)
    }

    /// The chosen bar's action as written, and its bar.
    var chosenBar: (row: TimelineRow, bar: TimelineBar, fields: ReelDraft.ActionFields)? {
        guard let k = bar, let d = draft, let (row, b) = sceneTimeline.bar(index: k) else { return nil }
        return (row, row.bars[b], d.actionFields(selection, k))
    }

    /// Bar n (from 1) of actor `name`'s row (the Debug arguments).
    func barRef(_ name: String, _ n: Int) -> (TimelineRow, Int)? {
        guard let row = sceneTimeline.row(name), row.bars.indices.contains(n - 1) else { return nil }
        return (row, n - 1)
    }
}

// MARK: the panel

struct TimelinePanel: View {
    @ObservedObject var model: ReelMakerModel
    /// The scene's length on the play head's clock, as the player times it (0: not drawn).
    let length: Double
    static let labelWidth: CGFloat = 160, rowHeight: CGFloat = 28, rulerHeight: CGFloat = 22, dividerHeight: CGFloat = 6

    var body: some View {
        let tl = model.sceneTimeline
        let bad = model.problemActions
        let total = max(1, length, tl.length)
        // the actors' rows, a divider and the four rows of words and camera; the panel scrolls when they don't fit
        let shown = max(1, tl.rows.count) + tl.extras.count
        let height = min(300, max(120, Self.rulerHeight + CGFloat(shown) * Self.rowHeight + Self.dividerHeight + 22))
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Text("Timeline").font(.headline)
                Text(String(format: "%.1f / %.0f s", model.playHead, length))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Spacer()
                Button { zoom(by: 0.5, fit: fitPPS(total)) } label: { Image(systemName: "minus.magnifyingglass") }
                    .help("Zoom out").accessibilityLabel("Zoom out")
                Button("Fit") { model.timelineZoom = nil }
                    .help("Fit the scene to the width").accessibilityIdentifier("maker.timeline.fit")
                Button { zoom(by: 2, fit: fitPPS(total)) } label: { Image(systemName: "plus.magnifyingglass") }
                    .help("Zoom in").accessibilityLabel("Zoom in")
            }
            .buttonStyle(.borderless)
            GeometryReader { geo in
                let avail = max(100, geo.size.width - Self.labelWidth - 4)
                let _ = rememberWidth(avail)
                let pps = model.timelineZoom ?? max(2, Double(avail) / total)
                ScrollView(.vertical) {
                    HStack(alignment: .top, spacing: 0) {
                        VStack(alignment: .leading, spacing: 0) {
                            Color.clear.frame(height: Self.rulerHeight)
                            ForEach(tl.rows, id: \.name) { row in label(row) }
                            if tl.rows.isEmpty {
                                Text("No actors yet.").font(.callout).foregroundStyle(.secondary).frame(height: Self.rowHeight)
                            }
                            if !tl.extras.isEmpty {
                                Divider().frame(height: Self.dividerHeight)
                                ForEach(tl.extras, id: \.kind) { r in TimelineExtraLabel(model: model, row: r) }
                            }
                        }
                        .frame(width: Self.labelWidth, alignment: .leading)
                        ScrollView(.horizontal) {
                            ZStack(alignment: .topLeading) {
                                VStack(alignment: .leading, spacing: 0) {
                                    TimelineRuler(model: model, length: length, lead: tl.lead, total: total, pps: pps)
                                    ForEach(Array(tl.rows.enumerated()), id: \.element.name) { i, row in
                                        TimelineTrack(model: model, row: row, timeline: tl, bad: bad, pps: pps, total: total, shade: i % 2 == 1)
                                    }
                                    if tl.rows.isEmpty && !tl.extras.isEmpty { Color.clear.frame(height: Self.rowHeight) }
                                    if !tl.extras.isEmpty {
                                        Divider().frame(height: Self.dividerHeight)
                                        ForEach(Array(tl.extras.enumerated()), id: \.element.kind) { i, r in
                                            TimelineExtraTrack(model: model, row: r, timeline: tl, pps: pps, total: total, shade: i % 2 == 1)
                                        }
                                    }
                                }
                                Rectangle()
                                    .fill(Color.red)
                                    .frame(width: 1.5, height: Self.rulerHeight + CGFloat(max(1, tl.rows.count) + tl.extras.count) * Self.rowHeight
                                           + (tl.extras.isEmpty ? 0 : Self.dividerHeight))
                                    .offset(x: CGFloat(model.playHead * pps) - 0.75)
                                    .allowsHitTesting(false)
                            }
                            .frame(width: CGFloat(total * pps), alignment: .leading)
                            .padding(.bottom, 12)       // room for the scroll bar
                        }
                        .scrollPosition($scroll)
                        // choosing a bar (in the inspector's list, from the check) or zooming brings it, or the play head, into view
                        .onChange(of: model.bar) { _, b in if b != nil { reveal(pps: pps, width: avail) } }
                        .onChange(of: model.word) { _, w in if w != nil { reveal(pps: pps, width: avail) } }
                        .onChange(of: model.timelineZoom) { _, _ in reveal(pps: pps, width: avail) }
                        .onAppear { reveal(pps: pps, width: avail) }
                    }
                }
            }
            .frame(height: height)
        }
        .focusable()
        .focusEffectDisabled()
        .onDeleteCommand { if model.word != nil { model.deleteWord() } else { model.deleteBar() } }
        .captionSheet(model)
        .sheet(item: Binding(get: { model.textPrompt.map(PromptItem.init) }, set: { if $0 == nil { model.textPrompt = nil } })) { item in
            TextPromptSheet(model: model, add: item.add)
        }
        .accessibilityIdentifier("maker.timeline")
    }

    @State private var scroll = ScrollPosition(edge: .leading)

    private func reveal(pps: Double, width: CGFloat) {
        let t = model.chosenBar?.bar.t0 ?? model.word.flatMap { model.extraItem($0)?.t0 } ?? model.playHead
        let x = CGFloat(t * pps)
        DispatchQueue.main.async { withAnimation { scroll.scrollTo(x: max(0, x - width * 0.15)) } }
    }

    /// The panel's width for bars, as last laid out (zooming from Fit starts at the fitted scale).
    @State private var barsWidth: CGFloat = 800
    private func rememberWidth(_ w: CGFloat) { if abs(w - barsWidth) > 0.5 { DispatchQueue.main.async { barsWidth = w } } }
    private func fitPPS(_ total: Double) -> Double { max(2, Double(barsWidth) / total) }

    private func zoom(by f: Double, fit: Double) {
        let now = model.timelineZoom ?? fit
        model.timelineZoom = min(400, max(2, now * f))
    }

    private func label(_ row: TimelineRow) -> some View {
        HStack(spacing: 4) {
            Image(systemName: Self.icon(row.kind)).foregroundStyle(.secondary).frame(width: 16)
            Button { if row.kind != .voice { model.commitText(); model.actor = row.name; model.syncPieceText() } } label: {
                Text(row.name + (row.kind == .voice ? " (voice)" : row.kind == .notDrawn ? " (not drawn)" : ""))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .fontWeight(model.actor == row.name ? .semibold : .regular)
            }
            .buttonStyle(.plain)
            .help(row.kind == .voice ? "An offstage voice: it speaks from off the picture" : "Choose \(row.name)")
            Spacer(minLength: 2)
            if row.kind != .voice {
                Menu { TimelineAddMenu(model: model, row: row) } label: { Image(systemName: "plus") }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("Add an action for \(row.name) at the play head")
                    .accessibilityLabel("Add an action for \(row.name)")
                    .accessibilityIdentifier("maker.timeline.add.\(row.name)")
            }
        }
        .padding(.trailing, 6)
        .frame(height: Self.rowHeight)
    }

    static func icon(_ k: TimelineRow.Kind) -> String {
        switch k {
        case .person: return "person"
        case .animal: return "pawprint"
        case .vehicle: return "car"
        case .still: return "snowflake"
        case .flier: return "airplane"
        case .voice: return "speaker.wave.2"
        case .notDrawn: return "questionmark.circle"
        }
    }
}

private struct PromptItem: Identifiable {
    let add: TimedAdd
    var id: String { "\(add.row.name)-\(add.verb)-\(add.at)" }
}

/// The time ruler: seconds across the scene (the card first, shaded). A click or a drag moves the play head.
struct TimelineRuler: View {
    @ObservedObject var model: ReelMakerModel
    let length: Double, lead: Double, total: Double, pps: Double

    var body: some View {
        let step = Self.step(pps)
        Canvas { ctx, size in
            if lead > 0 {
                ctx.fill(Path(CGRect(x: 0, y: 0, width: lead * pps, height: size.height)), with: .color(.secondary.opacity(0.18)))
                ctx.draw(Text("Card").font(.caption2).foregroundStyle(.secondary), at: CGPoint(x: lead * pps / 2, y: size.height / 2))
            }
            var t = 0.0
            while t <= total + 1e-9 {
                let x = t * pps
                if lead > 0 && t > 0 && t < lead { t += step; continue }     // the card's band says "Card" instead
                ctx.stroke(Path { p in p.move(to: CGPoint(x: x, y: size.height - 6)); p.addLine(to: CGPoint(x: x, y: size.height)) },
                           with: .color(.secondary), lineWidth: 1)
                ctx.draw(Text(Self.time(t)).font(.caption2).foregroundStyle(.secondary), at: CGPoint(x: x + 2, y: size.height / 2 - 2), anchor: .leading)
                t += step
            }
            ctx.stroke(Path { p in p.move(to: CGPoint(x: 0, y: size.height - 0.5)); p.addLine(to: CGPoint(x: size.width, y: size.height - 0.5)) },
                       with: .color(.secondary.opacity(0.5)), lineWidth: 1)
        }
        .frame(height: TimelinePanel.rulerHeight)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { v in
            guard length > 0 else { return }
            model.playHead = min(length, max(0, Double(v.location.x) / pps))
        })
        .accessibilityElement()
        .accessibilityLabel("Play head")
        .accessibilityValue(String(format: "%.1f of %.0f seconds", model.playHead, length))
        .accessibilityAdjustableAction { dir in
            let d = dir == .increment ? 0.5 : -0.5
            model.playHead = min(length, max(0, model.playHead + d))
        }
        .accessibilityIdentifier("maker.playhead")
    }

    /// Seconds between ticks, so labels stay some 60 points apart.
    static func step(_ pps: Double) -> Double {
        for s in [0.5, 1, 2, 5, 10, 15, 30, 60, 120, 300, 600] where s * pps >= 60 { return s }
        return 1200
    }

    static func time(_ t: Double) -> String {
        if t >= 60 { return String(format: "%d:%02d", Int(t) / 60, Int(t) % 60) }
        return t == t.rounded() ? "\(Int(t)) s" : String(format: "%.1f s", t)
    }
}

/// One actor's row of bars. A click on the empty row moves the play head there; a right-click adds an action at the
/// play head.
struct TimelineTrack: View {
    @ObservedObject var model: ReelMakerModel
    let row: TimelineRow
    let timeline: SceneTimeline
    let bad: Set<Int>
    let pps: Double, total: Double
    let shade: Bool

    var body: some View {
        let snaps = edges()
        ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(shade ? Color.secondary.opacity(0.06) : Color.clear)
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { p in
                    model.playHead = min(max(0, model.sceneLength(model.selection)), max(0, Double(p.x) / pps))
                }
            ForEach(Array(row.bars.enumerated()), id: \.element.index) { b, bar in
                TimelineBarView(model: model, row: row, b: b, bar: bar, pps: pps, edges: snaps,
                                chosen: model.bar == bar.index, problem: bad.contains(bar.index))
            }
        }
        .frame(width: CGFloat(total * pps), height: TimelinePanel.rowHeight, alignment: .topLeading)
        .contextMenu { if row.kind != .voice { TimelineAddMenu(model: model, row: row) } }
    }

    /// The times a dragged bar of this row snaps to: the other rows' bar ends and starts, and the play head.
    private func edges() -> [Double] {
        var out = [model.playHead, timeline.lead]
        for r in timeline.rows where r.name != row.name { for x in r.bars where x.kept { out.append(x.t0); out.append(x.t1) } }
        return out
    }
}

/// One bar: its verb and target (a say's or think's words), drawn from its start to its end. Drag it to move it, drag
/// its right edge to change its length, click it to choose it.
struct TimelineBarView: View {
    @ObservedObject var model: ReelMakerModel
    let row: TimelineRow, b: Int, bar: TimelineBar
    let pps: Double
    let edges: [Double]
    let chosen: Bool, problem: Bool
    @GestureState private var shift: CGFloat = 0
    @GestureState private var stretch: CGFloat = 0
    @State private var cursorPushed = false

    var body: some View {
        let h = TimelinePanel.rowHeight - 6
        let draggable = bar.kept && !model.checking && model.mode == .edit
        Group {
            if bar.kept {
                ZStack(alignment: .leading) {
                    shape
                    Text(bar.label)
                        .font(.caption)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .padding(.horizontal, 5)
                        .foregroundStyle(bar.isWait ? Color.secondary : Color.primary)
                    if problem {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.caption2)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .padding(.trailing, 8)
                    }
                    // the end: dragged to change the length
                    Rectangle()
                        .fill(Color.clear)
                        .frame(width: 7)
                        .contentShape(Rectangle())
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .onHover { inside in
                            if inside && draggable && !cursorPushed { NSCursor.resizeLeftRight.push(); cursorPushed = true }
                            else if !inside && cursorPushed { NSCursor.pop(); cursorPushed = false }
                        }
                        .onDisappear { if cursorPushed { NSCursor.pop(); cursorPushed = false } }
                        .highPriorityGesture(draggable ? resizeGesture : nil)
                }
                .frame(width: max(4, CGFloat(bar.length * pps) + stretch), height: h)
            } else {
                // left out: a mark at its turn
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color.red)
                    .frame(width: 3, height: h)
                    .overlay(alignment: .topLeading) {
                        Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 8)).foregroundStyle(.red).offset(x: 4, y: -2)
                    }
            }
        }
        .offset(x: CGFloat(bar.t0 * pps) + shift, y: 3)
        .gesture(draggable && !bar.isWait ? moveGesture : nil)
        .onTapGesture { model.chooseBar(row, b) }
        .help(tooltip)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.name): \(bar.label)")
        .accessibilityValue(bar.kept ? String(format: "from %.1f to %.1f seconds", bar.t0, bar.t1) : "left out")
        .accessibilityAddTraits(chosen ? [.isSelected, .isButton] : .isButton)
        .accessibilityAction { model.chooseBar(row, b) }
        .accessibilityIdentifier("maker.bar.\(row.name).\(bar.n)")
    }

    @ViewBuilder private var shape: some View {
        let r = RoundedRectangle(cornerRadius: 4)
        let stroke: Color = chosen ? .accentColor : (problem ? .red : (bar.isWait ? .secondary.opacity(0.6) : .accentColor.opacity(0.7)))
        ZStack {
            if bar.isWait {
                r.fill(Color.secondary.opacity(0.08))
                Hatch().stroke(Color.secondary.opacity(0.25), lineWidth: 1).clipShape(r)
            } else {
                r.fill(fill)
            }
            r.strokeBorder(stroke, style: StrokeStyle(lineWidth: chosen ? 2.5 : 1, dash: bar.isWait ? [3, 2] : []))
            if !bar.written && !bar.isWait {
                // a default length (3 s, or the reading time): a dashed end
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

    private var fill: Color {
        let w = bar.verb.lowercased()
        if w == "say" || w == "think" { return Color.yellow.opacity(0.35) }
        return Color.accentColor.opacity(0.22)
    }

    private var tooltip: String {
        guard bar.kept else { return "\(bar.label): left out of the scene (the check says why), so it takes no time." }
        var s = "\(bar.label)\nFrom \(String(format: "%.1f", bar.t0)) to \(String(format: "%.1f", bar.t1)) s"
        if bar.isWait { s += "\nA wait. Drag its end to make it longer or shorter." }
        else if bar.written { s += ", its seconds as written." }
        else {
            let w = bar.verb.lowercased()
            s += w == "say" || w == "think" ? ", the reading time (no seconds written)." : ", the default 3 s (no seconds written)."
        }
        if let t = bar.text { s += "\n“\(t)”" }
        return s
    }

    private var moveGesture: some Gesture {
        DragGesture(minimumDistance: 3)
            .updating($shift) { v, s, _ in s = v.translation.width }
            .onEnded { v in
                var start = bar.t0 + Double(v.translation.width) / pps
                let tol = 4 / pps
                if let e = Self.nearest(start, edges, tol) { start = e }
                else if let e = Self.nearest(start + bar.length, edges, tol) { start = e - bar.length }
                model.moveBar(row, b, to: start)
            }
    }

    private var resizeGesture: some Gesture {
        DragGesture(minimumDistance: 1)
            .updating($stretch) { v, s, _ in s = v.translation.width }
            .onEnded { v in
                var end = bar.t1 + Double(v.translation.width) / pps
                if let e = Self.nearest(end, edges, 4 / pps) { end = e }
                model.resizeBar(row, b, to: max(0, end - bar.t0))
            }
    }

    static func nearest(_ t: Double, _ edges: [Double], _ tol: Double) -> Double? {
        edges.filter { abs($0 - t) <= tol }.min { abs($0 - t) < abs($1 - t) }
    }
}

/// A wait's hatching.
private struct Hatch: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            var x = r.minX - r.height
            while x < r.maxX {
                p.move(to: CGPoint(x: x, y: r.maxY)); p.addLine(to: CGPoint(x: x + r.height, y: r.minY))
                x += 6
            }
        }
    }
}

/// The verbs house reels accept for the row's kind of actor, put in at the play head.
struct TimelineAddMenu: View {
    @ObservedObject var model: ReelMakerModel
    let row: TimelineRow

    var body: some View {
        Text("Add for \(row.name) at \(String(format: "%.1f", model.playHead)) s")
        Divider()
        ForEach(verbs, id: \.self) { v in item(v) }
    }

    /// The row's verbs. A sled (`moves_by: "still"`) has its own row kind with coast in it (RM7); a vehicle that
    /// neither rolls, flies nor says it is still (a sleigh, a walking machine) has a person's row, so its coast is added
    /// here (RM5b): any vehicle that doesn't fly can coast (FORMAT-2 §16.1).
    private var verbs: [String] {
        let base = ReelDraft.addVerbs(row.kind)
        guard !base.contains("coast"), let a = model.sceneActors.first(where: { $0.name == row.name }),
              model.isVehicle(a), !model.flies(a) else { return base }
        return base + ["coast"]
    }

    @ViewBuilder private func item(_ v: String) -> some View {
        let pieces = model.scenePieces.compactMap(\.id)
        let others = model.sceneActors.filter { $0.name != row.name }
        switch v {
        case "walk": Button("Walk To… (click the stage)") { model.startTimedGoTo(row, "walk") }
        case "sit":
            Button("Sit Here") { model.addTimed(row, "sit") }
            if row.kind != .animal { Button("Sit On… (click a seat)") { model.startTimedGoTo(row, "sit") } }
        case "stand": Button("Wait (Stand)") { model.addTimed(row, "stand") }
        case "say": Button("Say…") { model.textPrompt = TimedAdd(verb: "say", at: model.playHead, row: row) }
        case "think": Button("Think…") { model.textPrompt = TimedAdd(verb: "think", at: model.playHead, row: row) }
        case "take":
            Menu("Take") {
                ForEach(pieces, id: \.self) { id in Button(id) { model.addTimed(row, "take", [("what", .string(id))]) } }
                if pieces.isEmpty { Text("No named piece in the scene") }
            }
        case "give":
            Menu("Give To") {
                ForEach(others.filter { !model.isVehicle($0) && !model.isAnimal($0) }, id: \.name) { a in
                    Button(a.name) { model.addTimed(row, "give", [("to", .string(a.name))]) }
                }
            }
        case "board":
            Menu("Board") {
                ForEach(others.filter { model.isVehicle($0) }, id: \.name) { a in
                    Button(a.name) { model.addTimed(row, "board", [("into", .string(a.name))]) }
                }
            }
        case "alight": Button("Alight… (click where they get out to)") { model.startTimedGoTo(row, "alight") }
        case "climb":
            Menu("Climb") {
                ForEach(pieces, id: \.self) { id in Button(id) { model.addTimed(row, "climb", [("on", .string(id))]) } }
                if pieces.isEmpty { Text("No named piece in the scene") }
            }
        case "drive": Button("Drive To… (click the road)") { model.startTimedGoTo(row, "drive") }
        case "stop": Button("Stop (Wait)") { model.addTimed(row, "stop") }
        case "park": Button("Park") { model.addTimed(row, "park") }
        case "fly": Button("Fly To… (click the stage)") { model.startTimedGoTo(row, "fly") }
        case "coast": Button("Coast Down… (click the slope)") { model.startTimedGoTo(row, "coast") }
        default: EmptyView()
        }
    }
}

/// The words for a say or think from the add menu.
struct TextPromptSheet: View {
    @ObservedObject var model: ReelMakerModel
    let add: TimedAdd
    @State private var text = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(add.verb == "think" ? "What does \(add.row.name) think?" : "What does \(add.row.name) say?").font(.headline)
            TextField(add.verb == "think" ? "Thought" : "Line", text: $text, axis: .vertical)
                .lineLimit(2...5)
                .textFieldStyle(.roundedBorder)
                .frame(width: 360)
                .accessibilityIdentifier("maker.timeline.text")
            Text("At \(String(format: "%.1f", add.at)) s. It lasts its reading time until you drag its end; one balloon holds 140 characters.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: 360, alignment: .leading)
            HStack {
                Spacer()
                Button("Cancel") { model.textPrompt = nil; dismiss() }.keyboardShortcut(.cancelAction)
                Button("Add") {
                    let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !model.checking else { NSSound.beep(); return }      // the words stay; try again in a moment
                    model.textPrompt = nil
                    dismiss()
                    let saved = model.playHead
                    model.playHead = add.at
                    model.addTimed(add.row, add.verb, [("text", .string(words))])
                    model.playHead = saved
                }
                .keyboardShortcut(.defaultAction)
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
    }
}

/// The chosen bar's action in the cast inspector: its time, its seconds (empty: the default) and a say's words.
struct BarInspector: View {
    @ObservedObject var model: ReelMakerModel
    @State private var words = ""
    @State private var wordsFor: Int? = nil
    /// The words as they were when the field was filled: a commit goes to `wordsFor` only while that action still has
    /// them, so after a delete, an undo or a move the typed words never land on another action.
    @State private var wordsWere: String? = nil

    var body: some View {
        if let (row, bar, f) = model.chosenBar {
            VStack(alignment: .leading, spacing: 6) {
                Divider()
                Text("Action \(bar.n): \(bar.label)").font(.headline).lineLimit(2)
                Text(bar.kept ? String(format: "From %.1f to %.1f s, in turn after %@'s action before it.", bar.t0, bar.t1, row.name)
                              : "Left out of the scene; the check says why.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Text("Seconds").frame(width: 80, alignment: .trailing).foregroundStyle(.secondary)
                    TextField(bar.written ? "" : "default", value: Binding(get: { f.seconds }, set: { v in
                        guard let v else { model.setBarField("seconds", nil, "Use the Default Length"); return }
                        guard v.isFinite, v >= 0, v <= ReelDraft.maxSeconds else { NSSound.beep(); return }
                        if let s = f.seconds, abs(s - v) < 1e-9 { return }
                        model.setBarField("seconds", .double(v), "Change Length")
                    }), format: .number.precision(.fractionLength(0...3)))
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 90)
                        .multilineTextAlignment(.trailing)
                        .accessibilityIdentifier("maker.bar.seconds")
                    if bar.written {
                        Button("Default") { model.setBarField("seconds", nil, "Use the Default Length") }
                            .help("Take out its seconds: 3 s, or a say's reading time")
                    }
                }
                if f.text != nil {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("Words").frame(width: 80, alignment: .trailing).foregroundStyle(.secondary)
                        TextField("Words", text: $words, axis: .vertical)
                            .lineLimit(1...4)
                            .textFieldStyle(.roundedBorder)
                            .onSubmit { commitWords() }
                            .accessibilityIdentifier("maker.bar.text")
                    }
                    .onAppear { syncWords(f) }
                    .onChange(of: bar.index) { _, _ in commitWords(); syncWords(f) }      // keep what was typed for the last one
                    .onDisappear { commitWords() }
                }
                coastFields(bar)
                wordsFields(row, bar)
                if !f.kept.filter({ $0 != "caption" && $0 != "mark" }).isEmpty {
                    Text("Also written, and kept: " + f.kept.filter { $0 != "caption" && $0 != "mark" }.joined(separator: ", ")).font(.caption).foregroundStyle(.secondary)
                }
                Button("Delete Action") { model.deleteBar() }
                    .accessibilityIdentifier("maker.bar.delete")
            }
        }
    }

    /// A coast's slope (read only), riders (a switch for each person in the scene), where it ends and how (RM5b).
    @ViewBuilder private func coastFields(_ bar: TimelineBar) -> some View {
        let k = bar.index
        if let d = model.draft, d.isCoast(model.selection, k) {
            let c = d.coastFields(model.selection, k)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Slope").frame(width: 80, alignment: .trailing).foregroundStyle(.secondary)
                Text(c.down ?? "a written line").accessibilityIdentifier("maker.bar.slope")
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("Riders").frame(width: 80, alignment: .trailing).foregroundStyle(.secondary)
                    if model.coastPeople.isEmpty { Text("No people in the scene").foregroundStyle(.secondary) }
                }
                ForEach(model.coastPeople, id: \.self) { name in
                    Toggle(name, isOn: Binding(get: { c.riders.contains(name) }, set: { on in
                        var now = Set(c.riders)
                        if on { now.insert(name) } else { now.remove(name) }
                        model.editCoast(on ? "Add Rider" : "Remove Rider") { $0.setCoastRiders(model.selection, $1, now) }
                    }))
                    .padding(.leading, 88)
                    .accessibilityIdentifier("maker.bar.rider.\(name)")
                }
            }
            HStack(spacing: 8) {
                Text("Ends").frame(width: 80, alignment: .trailing).foregroundStyle(.secondary)
                Picker("Ends", selection: Binding(get: { c.cut }, set: { cut in
                    model.editCoast(cut ? "Coast Ends With a Cut" : "Coast Ends at Rest") { $0.setCoastEnds(model.selection, $1, cut: cut) }
                })) {
                    Text("Rest").tag(false)
                    Text("Cut").tag(true)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 140)
                .help("Rest slows to a stop; Cut is still going when the scene cuts away, so the coast must be the last thing in its scene")
                .accessibilityIdentifier("maker.bar.ends")
            }
            HStack(spacing: 8) {
                Text("To").frame(width: 80, alignment: .trailing).foregroundStyle(.secondary)
                TextField("the foot", value: Binding(get: { c.to }, set: { v in
                    guard let v else { model.editCoast("Coast to the Foot") { $0.setCoastTo(model.selection, $1, nil) }; return }
                    guard v.isFinite else { NSSound.beep(); return }
                    model.editCoast("Change Where the Coast Ends") { $0.setCoastTo(model.selection, $1, v) }
                }), format: .number.precision(.fractionLength(0)))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 90)
                    .multilineTextAlignment(.trailing)
                    .help("An x on the slope where the run ends; empty is the foot")
                    .accessibilityIdentifier("maker.bar.to")
            }
        }
    }

    /// The action's own caption (not for a say or a think, which the engine reads no caption on, nor an offstage voice)
    /// and horns (for a person with a house head). A mark written as one of the format's other names shows as on and
    /// stays as written until turned off.
    @ViewBuilder private func wordsFields(_ row: TimelineRow, _ bar: TimelineBar) -> some View {
        let k = bar.index, s = model.selection
        let verb = bar.verb.lowercased().trimmingCharacters(in: .whitespaces)
        let words: (caption: String?, mark: String?) = model.draft?.actionWords(s, k) ?? (nil, nil)
        if row.kind != .voice && verb != "say" && verb != "think" {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Caption").frame(width: 80, alignment: .trailing).foregroundStyle(.secondary)
                WordField(model: model, id: "action.caption.\(s).\(k)", current: { model.draft?.actionWords(s, k).caption ?? "" },
                          prompt: "None", limit: WordLimits.caption) { t in
                    let v = t.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard v.count <= WordLimits.caption else { return false }
                    model.setActionField(k, "caption", v.isEmpty ? nil : .string(v), v.isEmpty ? "Remove Caption" : "Change Caption")
                    return true
                }
            }
            .help("A caption that shows for as long as this action lasts; empty takes it out")
        }
        if row.kind == .person, let a = model.draft?.actor(s, row.name), model.recipe(of: a)?.houseHead != nil {
            let on = words.mark.map { ["horns", "devil-ears", "anti-halo"].contains($0) } ?? false
            Toggle("Horns: a mark on the head while this lasts", isOn: Binding(get: { on }, set: { v in
                if v == on { return }
                model.setActionField(k, "mark", v ? .string("horns") : nil, v ? "Add Horns" : "Remove Horns")
            }))
            .accessibilityIdentifier("maker.bar.horns")
        }
    }

    private func syncWords(_ f: ReelDraft.ActionFields) { words = f.text ?? ""; wordsFor = model.bar; wordsWere = f.text }

    /// The typed words, for the action they were typed for (it may no longer be the chosen one).
    private func commitWords() {
        guard let k = wordsFor, let was = wordsWere, words != was,
              let old = model.draft?.actionFields(model.selection, k).text, old == was else { return }
        let t = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { NSSound.beep(); words = old; return }
        model.setActionField(k, "text", .string(words), "Change Words")
    }
}
