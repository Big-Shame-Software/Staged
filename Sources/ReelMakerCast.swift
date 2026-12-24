import SwiftUI
import AppKit
import StageCore

// The reel maker's cast (RM3, D-0063): people, animals and vehicles dragged from the library onto the stage become the
// scene's actors; they are chosen, moved, nudged and deleted as pieces are; the cast inspector edits the fields a house
// reel's actor has (its drawing, look, head, what it holds, size, layer, glow, driver and start); and "Go to" turns a
// click on the stage into a place to go: the ground (a walk, or a vehicle's drive), a seat (sit on) or a vehicle
// (board into), each one action added to the end of the actor's list. House reels have no `window` action and their
// drawings have no window spots, so there is no window target (BACKLOG rm3-window-target). Every change is one edit
// through the document, written by ReelDraft into the reel's own text. The Go to overlay is this window's own drawing,
// never in a picture that is saved, played or exported.

/// "Go to" while it is on: with `retarget`, the next click changes where that action (its index in the scene's
/// `actions`) goes instead of adding one.
struct GoTo: Equatable {
    var retarget: Int? = nil
    /// From the timeline's add menu (RM4): the click makes this action, at this time, instead of one at the end.
    var insert: TimedAdd? = nil
}

/// An action the timeline's add menu puts in at the play head (RM4): its verb, the time, and the actor's row.
struct TimedAdd: Equatable {
    var verb: String
    var at: Double
    var row: TimelineRow
}

extension ReelMakerModel {
    /// The chosen scene's actors as written.
    var sceneActors: [ReelDraft.Actor] { draft?.actors(selection) ?? [] }

    /// The chosen actor, as written.
    var chosenActor: ReelDraft.Actor? { actor.flatMap { draft?.actor(selection, $0) } }

    /// The chosen actor's actions, in order.
    var chosenActions: [ReelDraft.Action] { actor.map { draft?.actions(selection, of: $0) ?? [] } ?? [] }

    /// The drawing an actor of the reel uses, as the drawn reel read it.
    func recipe(of a: ReelDraft.Actor) -> HouseRecipe? { a.use.flatMap { reel?.recipe($0) } }

    /// Whether actor `a` is a vehicle (by the drawn reel's recipe, else the library's word for it).
    func isVehicle(_ a: ReelDraft.Actor) -> Bool {
        if let r = recipe(of: a) { return r.isVehicle }
        return a.use.flatMap { MakerLibrary.shared.drawing(id: $0) }?.shape == "vehicle"
    }

    /// Whether actor `a` is a person (it has a head to set).
    func isPerson(_ a: ReelDraft.Actor) -> Bool {
        if let r = recipe(of: a) { return r.isPerson }
        return a.use.map { $0.split(separator: "/").dropFirst().first == "cast" } ?? false
    }

    /// The width of actor `a`'s drawing, in world units, as the loader measures it (its middle is half this from
    /// its x): the drawing's own, never the box drawn at the play head (a pose or a held prop would change that).
    func width(of a: ReelDraft.Actor) -> CGFloat {
        recipe(of: a).map { HouseReel.width($0, variant: a.variant, scale: CGFloat(a.scale ?? 1)) } ?? 0
    }

    /// The x a start `on` a piece has now, when it gives none: the drawn actor's middle less half its width.
    func onX(_ a: ReelDraft.Actor) -> Double {
        Double((chosenBox?.rect.midX ?? 0) - width(of: a) / 2)
    }

    /// Whether actor `a` is an animal: it walks, and sits where it is, but takes no seat and boards nothing.
    func isAnimal(_ a: ReelDraft.Actor) -> Bool {
        if let r = recipe(of: a) { return r.kind == "animal" }
        return a.use.map { $0.split(separator: "/").dropFirst().first == "animals" } ?? false
    }

    /// Whether actor `a` flies (a `moves_by: fly` drawing): Go to has no target for it (it flies with `fly`, which
    /// needs its seconds: RM4).
    func flies(_ a: ReelDraft.Actor) -> Bool { recipe(of: a)?.flies ?? false }

    /// The lanes of the chosen scene's road: the drawn layout's, else a street's (FORMAT-2 §2.2); none elsewhere.
    var sceneLanes: [CGFloat] {
        if let l = lastLayout, !l.lanes.isEmpty { return l.lanes }
        return sceneFrame == "street" ? [1700 + HouseReel.farLaneInset, 1880 - HouseReel.nearLaneInset] : []
    }

    /// Where a vehicle stands with its ground at `y` (FORMAT-2 §4.5: on the road): on the road, as it is; anywhere
    /// else, on the nearest lane, with a line saying so. A scene with no road keeps the y.
    func vehicleY(_ y: CGFloat, name: String) -> (CGFloat, String?) {
        let lanes = sceneLanes
        guard let far = lanes.first, let near = lanes.last else { return (y, nil) }
        let r = lastLayout?.road ?? (1700, 1880)
        if y >= r.y0 && y <= r.y1 { return (y, nil) }
        let lane = abs(y - far) <= abs(y - near) ? far : near
        return (lane, "\(name) stands on the road: moved to the \(lane == far ? "far" : "near") lane (y \(Int(lane))).")
    }

    /// The chosen actor dragged by `delta` (fractions of the picture): one edit at the end of the drag, moving its
    /// start by the same amount (a person's foot onto the band there, a vehicle onto the road). One standing `on` a
    /// piece moves only along; one with no start (inside a vehicle) doesn't move.
    func dragActor(by delta: CGSize) {
        guard mode == .edit else { return }
        commitText()
        guard let n = actor, let a = chosenActor, let l = stageLayout else { return }
        let p0 = l.world(unit: .zero), p1 = l.world(unit: CGPoint(x: delta.width, y: delta.height))
        let dx = Double(p1.x - p0.x), dy = Double(p1.y - p0.y)
        guard abs(dx) >= 0.5 || abs(dy) >= 0.5 else { return }
        switch a.start {
        case .point(let x, let y):
            var ny = StageBands.place(frame: sceneFrame, y: CGFloat(y + dy))
            if isVehicle(a) { let v = vehicleY(CGFloat(y + dy), name: n); ny = v.0; stageNote = v.1 }
            actorEdit("Move Actor") { $0.moveActor(self.selection, n, x: x + dx, y: Double(ny)) }
        case .on(_, let x):
            let base = x ?? onX(a)
            actorEdit("Move Actor") { $0.moveActor(self.selection, n, x: base + dx, y: nil) }
        case .none, .other:
            stageNote = "\(n) has no start of its own to move (it starts inside a vehicle, or its start isn't [x, y])."
        }
    }

    /// The arrow keys: the chosen actor's start moves `dx`, `dy` house units, exactly (no band is applied).
    func nudgeActor(dx: Double, dy: Double) {
        guard mode == .edit else { return }
        commitText()
        guard let n = actor, let a = chosenActor else { return }
        switch a.start {
        case .point(let x, let y): actorEdit("Nudge Actor") { $0.moveActor(self.selection, n, x: x + dx, y: y + dy) }
        case .on(_, let x):
            guard dx != 0 else { return }
            let base = x ?? onX(a)
            actorEdit("Nudge Actor") { $0.moveActor(self.selection, n, x: base + dx, y: nil) }
        case .none, .other: NSSound.beep()
        }
    }

    /// Delete: the chosen actor goes, with its actions and its place as a driver. When it has either, the window asks
    /// first and says what goes with it.
    func deleteActor() {
        guard mode == .edit else { return }
        commitText()
        guard let n = actor, let d = draft else { return }
        let r = d.removal(selection, n)
        if !r.isEmpty || r.mentions > 0 {
            let alert = NSAlert()
            alert.messageText = "Delete \(n)?"
            var parts: [String] = []
            if r.actions > 0 { parts.append("\(r.actions == 1 ? "Its one action goes" : "Its \(r.actions) actions go") with it.") }
            if !r.drives.isEmpty { parts.append("\(r.drives.joined(separator: " and ")) \(r.drives.count == 1 ? "loses its" : "lose their") driver.") }
            if !r.stranded.isEmpty { parts.append("\(r.stranded.joined(separator: " and ")) \(r.stranded.count == 1 ? "starts" : "start") inside it and will have nowhere to start; the check will list \(r.stranded.count == 1 ? "that" : "them").") }
            if r.mentions > 0 { parts.append("\(r.mentions == 1 ? "One other action or mark names" : "\(r.mentions) other actions or marks name") \(n); \(r.mentions == 1 ? "it stays" : "they stay"), and the check will list \(r.mentions == 1 ? "it" : "them").") }
            parts.append("You can undo this.")
            alert.informativeText = parts.joined(separator: " ")
            alert.addButton(withTitle: "Delete")
            alert.addButton(withTitle: "Cancel")
            alert.buttons.first?.hasDestructiveAction = true
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }
        removeChosenActor()
    }

    /// The removal itself, with no question (Debug arguments and after the alert).
    func removeChosenActor() {
        guard let n = actor, var d = draft, d.removeActor(selection, n) else { return }
        document?.apply(d, "Delete Actor", piece: PieceChoice.none)
    }

    /// One field of the chosen actor, from the inspector (nil removes it).
    func setActorField(_ key: String, _ v: ReelSource.Value?, _ name: String) {
        commitText()
        guard let n = actor else { return }
        actorEdit(name) { $0.setActor(self.selection, n, key, v) }
    }

    func setHeadField(_ key: String, _ v: ReelSource.Value?) {
        commitText()
        guard let n = actor else { return }
        actorEdit("Change Head") { $0.setHead(self.selection, n, key, v) }
    }

    func setHolds(_ use: String?) {
        commitText()
        guard let n = actor else { return }
        actorEdit(use == nil ? "Hold Nothing" : "Change What They Hold") { $0.setHolds(self.selection, n, use) }
    }

    func setStart(_ s: ReelDraft.Start) {
        commitText()
        guard let n = actor else { return }
        actorEdit("Change Start") { $0.setStart(self.selection, n, s) }
    }

    func removeAction(_ k: Int) {
        commitText()
        if goTo?.retarget != nil { goTo = GoTo() }      // a later action's index moves down with the removal
        actorEdit("Remove Action") { $0.removeAction(self.selection, k) }
    }

    /// "Sit down here": a `sit` with no seat, at the end of the actor's actions (they sit on the ground where they are).
    func sitHere() {
        commitText()
        guard let n = actor else { return }
        actorEdit("Sit Down") { $0.addAction(self.selection, actor: n, verb: "sit") != nil }
    }

    func actorEdit(_ name: String, _ change: (inout ReelDraft) -> Bool) {
        guard var d = draft, change(&d) else { return }
        document?.apply(d, name, piece: .keep)
    }

    /// A Go to click at `u` (fractions of the picture), for the chosen actor: a seat there is a `sit on`, a vehicle a
    /// `board into`, and anywhere else on the ground a walk (`to: [x, y]`, the same point a start is written with:
    /// the drawing's left edge and its ground line, so the actor stands with its middle on the click), or for a
    /// vehicle a drive (`to: x`, along its lane). A new action goes at the end of the actor's list; with `retarget`
    /// the click changes that action's target instead, when it is the same kind.
    func goTo(at u: CGPoint) {
        guard mode == .edit, let n = actor, let a = chosenActor, let l = stageLayout, var d = draft else { return }
        if let add = goTo?.insert { timedGoTo(at: u, add, layout: l); return }
        if flies(a) {
            NSSound.beep()
            stageNote = "\(n) flies: add a Fly To from its row in the timeline, then click where it goes."
            return
        }
        let w = l.world(unit: u)
        let vehicle = isVehicle(a)
        let half = Double(width(of: a) / 2)
        var target: ReelDraft.GoToTarget
        // an animal only walks: it sits where it is and boards nothing, so a seat or a vehicle is ground to it
        switch l.goToTarget(w, actor: n, vehicle: vehicle || isAnimal(a), slop: l.viewBox.width / 300) {
        case .piece(let k)?: target = .seat(k)
        case .actor(let v)?: target = .vehicle(v)
        case nil: target = vehicle ? .road(x: Double(w.x) - half)
                                   : .ground(x: Double(w.x) - half, y: Double(StageBands.place(frame: sceneFrame, y: w.y)))
        }
        if let k = goTo?.retarget {
            guard let old = d.actions(selection).first(where: { $0.index == k }), old.actor == n else { goTo = GoTo(); return }
            if d.isCoast(selection, k) {     // a coast goes down a slope: the click picks a piece that has one (RM5b)
                guard let p = l.slopePiece(w, slop: l.viewBox.width / 300) else {
                    NSSound.beep()
                    stageNote = "Click a slope for the coast, or press Esc."
                    return
                }
                target = .slope(p)
            }
            guard d.retarget(selection, k, target) else {
                NSSound.beep()
                let num = chosenActions.firstIndex(of: old).map { $0 + 1 } ?? 0
                stageNote = "That click is a \(target.verb); action \(num) is a \(old.verb ?? "?"). Click a \(Self.targetWords(old.verb ?? "")), or press Esc."
                return
            }
            stageNote = nil
            document?.apply(d, "Change Where It Goes", piece: .keep)
            goTo = GoTo()
            return
        }
        guard d.goTo(selection, n, target) != nil else { return }
        stageNote = nil
        let name: String
        switch target {
        case .ground: name = "Walk To"
        case .road: name = "Drive To"
        case .seat: name = "Sit On \(d.actions(selection).last?.on ?? "Seat")"
        case .vehicle(let v): name = "Board \(v)"
        case .slope: name = "Coast Down"
        }
        document?.apply(d, name, piece: .keep)
    }

    static func targetWords(_ verb: String) -> String {
        switch ReelDraft.targetKind(ofVerb: verb) {
        case "seat"?: return "seat"
        case "vehicle"?: return "vehicle"
        case "lane"?: return "point on the road"
        case "slope"?: return "slope"
        default: return "point on the ground"
        }
    }

    /// The scene, actor and action a check line names, chosen (Edit).
    func selectProblemActor(_ line: String) -> Bool {
        guard let (s, n, _) = draft?.actor(forProblem: line) else { return false }
        commitText()
        mode = .edit
        choose(s)
        actor = n
        syncPieceText()
        return true
    }

    /// A plain line for an action, for the inspector's list.
    func describe(_ a: ReelDraft.Action) -> String {
        guard a.isObject else { return "(not a block of fields)" }
        let v = a.verb ?? "(no verb)"
        if let p = a.toPoint { return "\(v) to \(Self.num(p.x)), \(Self.num(p.y))" }
        if let x = a.toX { return "\(v) to x \(Self.num(x))" }
        if let s = a.on { return "\(v) on \(s)" }
        if let s = a.into { return "\(v) into \(s)" }
        if let s = a.from { return "\(v) from \(s)" + (a.toName.map { " to \($0)" } ?? "") }
        if let s = a.toName { return "\(v) to \(s)" }
        if v == "sit" { return "sit on the ground" }
        return v
    }

    static func num(_ d: Double) -> String { d == d.rounded() && abs(d) < 1e9 ? String(Int(d)) : String(d) }
}

// MARK: the Go to overlay

/// While Go to is on: the places the chosen actor can go, drawn over the stage (never into a picture). Seats and
/// vehicles get a box and a label; a vehicle's lanes are lines across the road; the targets of the actor's walks and
/// drives are numbered dots, in order.
struct GoToOverlay: View {
    @ObservedObject var model: ReelMakerModel
    let layout: StageLayout
    let size: CGSize

    var body: some View {
        let me = model.actor
        let vehicle = model.chosenActor.map(model.isVehicle) ?? false
        ZStack(alignment: .topLeading) {
            Rectangle().fill(Color.black.opacity(0.08))
            if vehicle {
                ForEach(model.sceneLanes, id: \.self) { y in
                    let p = point(CGPoint(x: layout.viewBox.minX, y: y))
                    Path { path in path.move(to: CGPoint(x: 0, y: p.y)); path.addLine(to: CGPoint(x: size.width, y: p.y)) }
                        .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [8, 5]))
                    tag(y == model.sceneLanes.first ? "Far lane" : "Near lane").position(x: 50, y: p.y - 10)
                }
            } else {
                ForEach(Array(layout.boxes.enumerated()), id: \.offset) { _, b in
                    if (b.seat || b.vehicle) && b.actor != me {
                        let r = rect(b.rect)
                        RoundedRectangle(cornerRadius: 3)
                            .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [5, 3]))
                            .background(RoundedRectangle(cornerRadius: 3).fill(Color.accentColor.opacity(0.12)))
                            .frame(width: max(10, r.width), height: max(10, r.height))
                            .offset(x: r.minX, y: r.minY)
                        tag(b.seat ? "Sit on \(seatName(b))" : "Board \(b.actor ?? "")")
                            .position(x: r.midX, y: max(10, r.minY - 10))
                    }
                }
            }
            ForEach(Array(model.chosenActions.enumerated()), id: \.offset) { i, a in
                if let p = target(a) {
                    let q = point(p)
                    ZStack {
                        Circle().fill(model.goTo?.retarget == a.index ? Color.orange : Color.accentColor)
                        Circle().stroke(Color.white, lineWidth: 1.5)
                        Text("\(i + 1)").font(.caption2.bold()).foregroundStyle(.white)
                    }
                    .frame(width: 18, height: 18)
                    .position(q)
                }
            }
            VStack {
                Spacer()
                tag(model.goTo?.retarget != nil ? "Click where this action goes instead. Esc stops."
                    : vehicle ? "Go to: click the road for a drive. Esc stops."
                    : "Go to: click the ground to walk there, a seat to sit on it, a vehicle to board it. Esc stops.")
                    .padding(6)
            }
            .frame(width: size.width, height: size.height)
        }
        .frame(width: size.width, height: size.height)
    }

    private func seatName(_ b: StageLayout.Box) -> String {
        guard let k = b.piece, let p = model.scenePieces.first(where: { $0.index == k }) else { return "this" }
        return p.id ?? (p.use?.split(separator: "/").last.map(String.init) ?? "this")
    }

    /// Where an action's target is drawn: a walk's point (the actor's middle), a drive's x on the lane it keeps.
    private func target(_ a: ReelDraft.Action) -> CGPoint? {
        let half = model.chosenActor.map { model.width(of: $0) / 2 } ?? 0
        if let p = a.toPoint { return CGPoint(x: CGFloat(p.x) + half, y: CGFloat(p.y)) }
        if let x = a.toX {
            // a drive keeps to the lane the vehicle starts on
            var lane = model.sceneLanes.last ?? model.chosenBox?.ground ?? 0
            if case .point(_, let y)? = model.chosenActor?.start, let l = layout.nearestLane(CGFloat(y)) { lane = l }
            return CGPoint(x: CGFloat(x) + half, y: lane)
        }
        return nil
    }

    private func point(_ w: CGPoint) -> CGPoint {
        let u = layout.unit(world: w)
        return CGPoint(x: u.x * size.width, y: u.y * size.height)
    }

    private func rect(_ w: CGRect) -> CGRect {
        let r = layout.unit(world: w)
        return CGRect(x: r.minX * size.width, y: r.minY * size.height, width: r.width * size.width, height: r.height * size.height)
    }

    private func tag(_ s: String) -> some View {
        Text(s).font(.caption.weight(.semibold))
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 4))
            .fixedSize()
    }
}

// MARK: the cast inspector

struct CastInspector: View {
    @ObservedObject var model: ReelMakerModel
    var focus: FocusState<ReelMakerView.Field?>.Binding
    private static let number: FloatingPointFormatStyle<Double> = .number.grouping(.never).precision(.fractionLength(0...6))

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Inspector").font(.headline).padding(.horizontal, 12).padding(.top, 12).padding(.bottom, 6)
            Divider()
            if let a = model.chosenActor { ScrollView { form(a).padding(12) } }
        }
        .accessibilityIdentifier("maker.inspector")
    }

    @ViewBuilder private func form(_ a: ReelDraft.Actor) -> some View {
        let use = a.use ?? ""
        let recipe = model.recipe(of: a)
        let drawingName = MakerLibrary.shared.drawing(id: use)?.name ?? recipe?.name ?? use
        let vehicle = model.isVehicle(a), person = model.isPerson(a)
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(drawingName.isEmpty ? "An actor" : drawingName).font(.title3.weight(.semibold))
                Text(use).font(.caption.monospaced()).foregroundStyle(.secondary).textSelection(.enabled)
                if model.chosenBox == nil && !model.checking {
                    Label(a.start == .none ? "Not drawn now: inside a vehicle, or the check below says why." : "Not drawn now: the check below says why.",
                          systemImage: "exclamationmark.triangle").font(.caption)
                }
                if let l = MakerLibrary.shared.licences[use] {
                    Label("Licensed (\u{201C}\(l)\u{201D}): a reel that uses it can't be exported as a web page or shared.", systemImage: "c.circle")
                        .font(.caption).fixedSize(horizontal: false, vertical: true)
                }
            }
            if !a.isObject {
                Text("This entry isn't a block of fields, so the reel maker can only delete it.").foregroundStyle(.secondary)
            } else {
                row("Name") {
                    TextField("Name", text: $model.actorNameText)
                        .textFieldStyle(.roundedBorder)
                        .focused(focus, equals: .actorName)
                        .onSubmit { model.commitText() }
                        .help("The actor's name: its actions, its start and a driver name it by. Renaming changes them all.")
                        .accessibilityIdentifier("maker.actor.name")
                }
                row("Drawing") {
                    let kin = kindred(use)
                    Picker("Drawing", selection: Binding(get: { use }, set: { model.setActorField("use", .string($0), "Change Drawing") })) {
                        ForEach(kin, id: \.drawingID) { Text($0.name).tag($0.drawingID) }
                        if !kin.contains(where: { $0.drawingID == use }) { Text(drawingName).tag(use) }
                    }
                    .labelsHidden()
                    .help("Another drawing of the same kind from the library")
                    .accessibilityIdentifier("maker.actor.use")
                }
                let variants = recipe.map(HouseReel.variants) ?? []
                row("Look") {
                    Picker("Look", selection: Binding(get: { a.variant ?? "" },
                                                      set: { model.setActorField("variant", $0.isEmpty ? nil : .string($0), "Change Look") })) {
                        Text("Plain").tag("")
                        ForEach(variants, id: \.self) { Text($0).tag($0) }
                        if let v = a.variant, !variants.contains(v) { Text("\(v) (not in the drawing)").tag(v) }
                    }
                    .labelsHidden()
                    .disabled(variants.isEmpty && a.variant == nil)
                    .help(vehicle ? "A vehicle's livery is one of its looks (POLICE, AMBULANCE)" : "Clothes and other looks the drawing has")
                    .accessibilityIdentifier("maker.actor.variant")
                }
                if person { head(a, recipe) }
                startRows(a)
                if !vehicle {
                    row("Holds") {
                        let props = MakerLibrary.shared.groups.flatMap(\.drawings).filter { $0.source == "interiors" }
                        Picker("Holds", selection: Binding(get: { a.holds ?? "" }, set: { model.setHolds($0.isEmpty ? nil : $0) })) {
                            Text("Nothing").tag("")
                            ForEach(props, id: \.drawingID) { Text($0.name).tag($0.drawingID) }
                            if let h = a.holds, !props.contains(where: { $0.drawingID == h }) { Text(h).tag(h) }
                        }
                        .labelsHidden()
                        .help("A drawing held in the hand from the start")
                        .accessibilityIdentifier("maker.actor.holds")
                    }
                }
                if vehicle {
                    row("Driver") {
                        let people = model.sceneActors.filter { $0.name != a.name && model.isPerson($0) }.map(\.name)
                        Picker("Driver", selection: Binding(get: { a.driver ?? "" },
                                                            set: { model.setActorField("driver", $0.isEmpty ? nil : .string($0), "Change Driver") })) {
                            Text("Nobody").tag("")
                            ForEach(people, id: \.self) { Text($0).tag($0) }
                            if let d = a.driver, !people.contains(d) { Text("\(d) (not a person in this scene)").tag(d) }
                        }
                        .labelsHidden()
                        .help("A person in this scene, drawn at the wheel; they start inside")
                        .accessibilityIdentifier("maker.actor.driver")
                    }
                }
                row("Size") {
                    numberField("1", a.scale) { v in
                        guard v >= 0.001, v <= 100 else { NSSound.beep(); return }
                        model.setActorField("scale", v == 1 ? nil : .double(v), "Change Size")
                    }
                    .help("1 is the drawing's own size")
                    .accessibilityIdentifier("maker.actor.scale")
                }
                row("Layer") {
                    numberField("0", a.layer) { model.setActorField("layer", $0 == 0 ? nil : .double($0), "Change Layer") }
                        .help("A higher layer is drawn over a lower one, wherever it stands")
                        .accessibilityIdentifier("maker.actor.layer")
                }
                Toggle("Glow at night", isOn: Binding(get: { a.glow }, set: { model.setActorField("glow", .bool($0), "Change Glow") }))
                if !a.keptKeys.isEmpty {
                    Text("Also kept as written: \(a.keptKeys.joined(separator: ", ")).")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Divider()
                actionList(a, vehicle: vehicle)
            }
            Button(role: .destructive) { model.deleteActor() } label: { Label("Delete Actor", systemImage: "trash") }
                .accessibilityIdentifier("maker.actor.delete")
        }
    }

    @ViewBuilder private func head(_ a: ReelDraft.Actor, _ r: HouseRecipe?) -> some View {
        let h = r?.houseHead
        row("Skin") {
            Picker("Skin", selection: Binding(get: { a.head["skin"] ?? "" }, set: { model.setHeadField("skin", $0.isEmpty ? nil : .string($0)) })) {
                Text("The drawing's (\(h?.skin ?? "skin2"))").tag("")
                ForEach(ReelDraft.headSkins, id: \.self) { Text($0).tag($0) }
            }
            .labelsHidden()
            .accessibilityIdentifier("maker.actor.skin")
        }
        row("Hair") {
            Picker("Hair", selection: Binding(get: { a.head["top"] ?? "" }, set: { model.setHeadField("top", $0.isEmpty ? nil : .string($0)) })) {
                Text("The drawing's (\(h?.top ?? "short"))").tag("")
                ForEach(ReelDraft.headTops, id: \.self) { Text($0).tag($0) }
            }
            .labelsHidden()
            .accessibilityIdentifier("maker.actor.top")
        }
        row("Hair colour") {
            TextField(h?.colour.map { String(format: "#%02x%02x%02x", $0.r, $0.g, $0.b) } ?? "#rrggbb", text: Binding(
                get: { a.head["colour"] ?? "" },
                set: { s in
                    let t = s.trimmingCharacters(in: .whitespaces)
                    if t.isEmpty { model.setHeadField("colour", nil) }
                    else if t.count == 7, t.hasPrefix("#"), t.dropFirst().allSatisfy(\.isHexDigit) { model.setHeadField("colour", .string(t.lowercased())) }
                }))
                .textFieldStyle(.roundedBorder)
                .frame(width: 100)
                .help("A colour as #rrggbb; empty is the drawing's")
                .accessibilityIdentifier("maker.actor.colour")
        }
        headToggle("Moustache", "moustache", a, drawing: h?.moustache ?? false)
        headToggle("A child's head", "child", a, drawing: h?.child ?? false)
    }

    /// A head flag: set when it differs from the drawing's own, removed when it matches it.
    private func headToggle(_ title: String, _ key: String, _ a: ReelDraft.Actor, drawing: Bool) -> some View {
        Toggle(title, isOn: Binding(get: { a.head[key].map { $0 == "true" } ?? drawing },
                                    set: { v in model.setHeadField(key, v == drawing ? nil : .bool(v)) }))
            .accessibilityIdentifier("maker.actor.\(key)")
    }

    @ViewBuilder private func startRows(_ a: ReelDraft.Actor) -> some View {
        let named = model.scenePieces.compactMap(\.id)
        row("Starts") {
            let tag: String = { switch a.start { case .none: return "inside"; case .point: return "ground"; case .on(let p, _): return "on:" + p; case .other: return "other" } }()
            Picker("Starts", selection: Binding(get: { tag }, set: { v in
                let x = model.chosenBox == nil ? 900 : model.onX(a), g = Double(model.chosenBox?.ground ?? StageBands.main(frame: model.sceneFrame))
                if v == "inside" { model.setStart(.none) }
                else if v == "ground" { model.setStart(.point(x: x.rounded(), y: g.rounded())) }
                else if v.hasPrefix("on:") { model.setStart(.on(String(v.dropFirst(3)), x: nil)) }
            })) {
                Text("On the ground").tag("ground")
                ForEach(named, id: \.self) { Text("On \($0)").tag("on:" + $0) }
                Text("Inside (a driver or rider)").tag("inside")
                if case .on(let p, _) = a.start, !named.contains(p) { Text("On \(p) (not a piece here)").tag("on:" + p) }
                if a.start == .other { Text("As written").tag("other") }
            }
            .labelsHidden()
            .help("Where the actor stands when the scene starts")
            .accessibilityIdentifier("maker.actor.start")
        }
        switch a.start {
        case .point(let x, let y):
            row("X") { numberField("X", x) { model.setStart(.point(x: $0, y: y)) }.accessibilityIdentifier("maker.actor.x") }
            row("Y") { numberField("Y", y) { model.setStart(.point(x: x, y: $0)) }.accessibilityIdentifier("maker.actor.y") }
        case .on(let p, let x):
            row("X") { numberField("Middle", x) { model.setStart(.on(p, x: $0)) }.accessibilityIdentifier("maker.actor.x") }
        case .none, .other:
            EmptyView()
        }
    }

    @ViewBuilder private func actionList(_ a: ReelDraft.Actor, vehicle: Bool) -> some View {
        let list = model.chosenActions
        HStack {
            Text("Actions").font(.headline)
            Spacer()
            Toggle(isOn: Binding(get: { model.goTo != nil }, set: { model.goTo = $0 ? GoTo() : nil })) {
                Label("Go to", systemImage: "scope")
            }
            .toggleStyle(.button)
            .help(vehicle ? "Click the road for where it drives to" : "Click the ground to walk there, a seat to sit on it, a vehicle to board it")
            .accessibilityIdentifier("maker.actor.goto")
        }
        if list.isEmpty {
            Text("No actions yet. Turn on Go to and click the stage.").font(.callout).foregroundStyle(.secondary)
        }
        ForEach(Array(list.enumerated()), id: \.offset) { i, act in
            HStack(spacing: 6) {
                Button { if let row = model.sceneTimeline.row(a.name) { model.chooseBar(row, i) } } label: {
                    Text("\(i + 1). \(model.describe(act))")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .foregroundStyle(model.goTo?.retarget == act.index ? Color.orange : Color.primary)
                        .fontWeight(model.bar == act.index ? .semibold : .regular)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Choose this action's bar in the timeline")
                if act.verb.flatMap(ReelDraft.targetKind(ofVerb:)) != nil {
                    Button { model.goTo = GoTo(retarget: act.index) } label: { Image(systemName: "scope") }
                        .buttonStyle(.borderless)
                        .help("Click the stage to change where it goes")
                        .accessibilityLabel("Change where action \(i + 1) goes")
                }
                Button { model.removeAction(act.index) } label: { Image(systemName: "minus.circle") }
                    .buttonStyle(.borderless)
                    .help("Remove this action")
                    .accessibilityLabel("Remove action \(i + 1)")
            }
            .accessibilityIdentifier("maker.actor.action.\(i + 1)")
        }
        if !vehicle {
            Button("Sit Down Here") { model.sitHere() }
                .help("Add a sit on the ground where they are by then")
                .accessibilityIdentifier("maker.actor.sitHere")
        }
        Text("Drag the bars in the timeline to set when each action happens and how long it lasts.").font(.caption).foregroundStyle(.secondary)
        BarInspector(model: model)
    }

    /// The library's drawings of the same kind as `use` (people, animals or vehicles).
    private func kindred(_ use: String) -> [CatalogueDrawing] {
        let all = MakerLibrary.shared.groups.flatMap(\.drawings)
        guard let me = all.first(where: { $0.drawingID == use }) else { return [] }
        var seen = Set<String>()
        return all.filter { d in
            let same = me.shape == "vehicle" ? d.shape == "vehicle" : d.source == me.source
            return same && seen.insert(d.drawingID).inserted
        }
    }

    private func row<C: View>(_ label: String, @ViewBuilder _ content: () -> C) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label).frame(width: 80, alignment: .trailing).foregroundStyle(.secondary)
            content().frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func numberField(_ prompt: String, _ value: Double?, _ set: @escaping (Double) -> Void) -> some View {
        TextField(prompt, value: Binding(get: { value }, set: { v in
            guard let v, v.isFinite else { return }
            if let value, v.formatted(Self.number) == value.formatted(Self.number) { return }
            guard abs(v) <= 100_000 else { NSSound.beep(); return }
            set(v)
        }), format: Self.number)
            .textFieldStyle(.roundedBorder)
            .frame(width: 90)
            .multilineTextAlignment(.trailing)
    }
}
