import SwiftUI
import AppKit
import StageCore

// The reel maker's stage, for pieces (RM2, D-0062): the library panel of the Catalogue's drawings, a drop onto the
// stage, click to select, drag to move, the arrow keys to nudge, Delete to remove, and the inspector for the chosen
// piece. Every change is one edit through the document (undoable) and goes into the reel's text by ReelDraft, which
// changes only the values it names. Where things are on the stage comes from StageCore (`HouseReel.layout`), from the
// same drawing the stage shows; the selection outline is this window's own overlay, drawn over the picture, and is
// never in a picture that is saved, played or exported.

// MARK: the library

/// The drawings a scene can be built from: the Catalogue's stock (house stock first, then the stock of the reels on
/// this Mac): settings and interiors (pieces, RM2), and people, animals and vehicles (actors, RM3). The same data as
/// Window ▸ Catalogue (CatalogueBrowser), read once, off the main thread; it reads only.
final class MakerLibrary: ObservableObject {
    static let shared = MakerLibrary()

    @Published private(set) var groups: [CatalogueGroup] = []
    @Published private(set) var loaded = false
    /// Each drawing's licence, by drawing id, once read (HT1: a reel using one can't be exported as a web page).
    @Published private(set) var licences: [String: String] = [:]
    private var loading = false

    static let kinds = ["cast", "animals", "settings", "interiors"]

    /// Whether a library drawing goes on the stage as an actor (a person, an animal, a vehicle) rather than a piece.
    static func isActor(_ d: CatalogueDrawing) -> Bool {
        d.source == "cast" || d.source == "animals" || d.shape == "vehicle" || d.shape == "person" || d.shape == "animal"
    }
    /// What a drag from the library carries: this prefix, then the drawing's group and id.
    static let dragPrefix = "staged-drawing:"

    /// Reads the library, or reads it again (a reel file added since shows its stock); the old list stays on screen
    /// until the new one is ready.
    func load() {
        guard !loading, let house = CatalogueModel.houseFolder else { return }
        loading = true
        let store = CatalogueModel.storeRoot
        DispatchQueue.global(qos: .userInitiated).async {
            let b = CatalogueBrowser.load(house: house, store: store)
            let found = (b.groups(in: .houseStock) + b.groups(in: .fromReels)).compactMap { g -> CatalogueGroup? in
                // people and animals first in a group, then the rest as the Catalogue lists them
                let ds = g.drawings.filter { Self.kinds.contains($0.source) && $0.use == .stock }
                    .enumerated().sorted { a, b in
                        let ra = Self.kinds.firstIndex(of: a.element.source) ?? 9, rb = Self.kinds.firstIndex(of: b.element.source) ?? 9
                        return ra != rb ? ra < rb : a.offset < b.offset
                    }.map(\.element)
                return ds.isEmpty ? nil : CatalogueGroup(id: g.id, section: g.section, title: g.title, drawings: ds)
            }
            // within each section, people and animals first, then settings and interiors (the Catalogue's order otherwise)
            func rank(_ g: CatalogueGroup) -> Int { g.drawings.map { Self.kinds.firstIndex(of: $0.source) ?? 9 }.min() ?? 9 }
            let gs = found.enumerated().sorted { a, b in
                (a.element.section.rawValue, rank(a.element), a.offset) < (b.element.section.rawValue, rank(b.element), b.offset)
            }.map(\.element)
            var lic: [String: String] = [:]
            for d in gs.flatMap(\.drawings) where lic[d.drawingID] == nil {
                autoreleasepool { if let l = CatalogueBrowser.readRecipe(d.file)?.licence { lic[d.drawingID] = l } }
            }
            DispatchQueue.main.async {
                self.groups = gs
                self.licences = lic
                self.loaded = true
                self.loading = false
            }
        }
    }

    func search(_ q: String) -> [CatalogueGroup] { CatalogueBrowser(groups: groups).search(q) }

    /// The drawing a drag names, if it came from this library.
    func drawing(dragged s: String) -> CatalogueDrawing? {
        guard s.hasPrefix(Self.dragPrefix) else { return nil }
        let key = String(s.dropFirst(Self.dragPrefix.count))
        return groups.lazy.flatMap(\.drawings).first { $0.id == key }
    }

    func drawing(id: String) -> CatalogueDrawing? { groups.lazy.flatMap(\.drawings).first { $0.drawingID == id } }
}

struct LibraryPanel: View {
    @ObservedObject var library = MakerLibrary.shared
    @ObservedObject var model: ReelMakerModel
    @State private var query = ""
    private let columns = [GridItem(.adaptive(minimum: 74, maximum: 92), spacing: 8)]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Library").font(.headline)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            TextField("Search the library", text: $query)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 10)
                .accessibilityIdentifier("maker.library.search")
            if !library.loaded {
                ProgressView("Reading the catalogue…").frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                let shown = library.search(query)
                if shown.isEmpty {
                    Text(query.isEmpty ? "No drawings found." : "No drawing is called that.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
                            ForEach(shown) { g in
                                Section {
                                    ForEach(g.drawings) { d in tile(d) }
                                } header: {
                                    Text(g.section == .houseStock ? "House stock: \(g.title)" : "From \(g.title)")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.top, 6)
                                }
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.bottom, 10)
                    }
                    .accessibilityIdentifier("maker.library")
                }
            }
            Text("Drag a drawing onto the stage, or double-click it.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
        }
        .onAppear { library.load() }
    }

    private func tile(_ d: CatalogueDrawing) -> some View {
        let licence = library.licences[d.drawingID]
        return LibraryTile(drawing: d, licensed: licence != nil)
            .onTapGesture(count: 2) { model.addToStage(d) }
            .draggable(MakerLibrary.dragPrefix + d.id) {
                LibraryTile(drawing: d, licensed: licence != nil).frame(width: 80)
            }
            .contextMenu {
                Button("Add to Stage") { model.addToStage(d) }
                    .disabled(model.mode == .play)
                if d.shape == "vehicle" {
                    Button("Add as a Piece That Stays Put") { model.drop(d, at: nil, asPiece: true) }
                        .disabled(model.mode == .play)
                }
            }
            .help(licence.map { "\(d.name). It carries a licence (\u{201C}\($0)\u{201D}), so a reel that uses it can't be exported as a web page or shared." }
                  ?? (MakerLibrary.isActor(d) ? "\(d.name): drag it onto the stage to add it to the cast" : "\(d.name): drag it onto the stage"))
    }
}

/// A library drawing: its picture on house paper and its name, with a plain mark when it carries a licence.
struct LibraryTile: View {
    let drawing: CatalogueDrawing
    let licensed: Bool
    @Environment(\.displayScale) private var scale
    @State private var image: CGImage? = nil
    static let picture = CGSize(width: 74, height: 62)

    var body: some View {
        VStack(spacing: 3) {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 6).fill(housePaper)
                if let image {
                    Image(decorative: image, scale: scale).resizable().interpolation(.high)
                } else {
                    ProgressView().controlSize(.small).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                if licensed {
                    Image(systemName: "c.circle")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .padding(3)
                        .background(.regularMaterial, in: Circle())
                        .padding(2)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: Self.picture.width, height: Self.picture.height)
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1))
            Text(drawing.name + (licensed ? " (licensed)" : ""))
                .font(.caption)
                .lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.center)
                .frame(width: Self.picture.width + 8)
        }
        .contentShape(Rectangle())
        .task(id: drawing.file) {
            let px = CGSize(width: Self.picture.width * scale, height: Self.picture.height * scale)
            image = CatalogueThumbnails.shared.cached(drawing.file, pixels: px)
            if image == nil {
                let img = await CatalogueThumbnails.shared.image(drawing.file, pixels: px)
                if !Task.isCancelled { image = img }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(drawing.name)
        .accessibilityValue(licensed ? "Licensed: a reel that uses it can't be exported" : "Stock")
        .accessibilityHint("Double-click to add it to the stage")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("maker.drawing.\(drawing.drawingID)")
    }
}

// MARK: the model's pieces

extension ReelMakerModel {
    /// The frame of the chosen scene (`street`, `room`, `open`).
    var sceneFrame: String {
        guard let d = draft, d.scenes.indices.contains(selection) else { return "open" }
        return d.scenes[selection].frame ?? "open"
    }

    /// The chosen scene's pieces as written.
    var scenePieces: [ReelDraft.Piece] { draft?.pieces(selection) ?? [] }

    /// The chosen piece, as written.
    var chosenPiece: ReelDraft.Piece? { piece.flatMap { draft?.piece(selection, $0) } }

    /// Where the chosen scene's pieces lie now (Edit, at the play head); nil in Play, during a card, or when the scene
    /// isn't drawn.
    /// While a check is running the drawn reel is older than the draft, and its piece numbers may be too, so there is
    /// none (no outline, no click, no drag) until the check catches up; `lastLayout` keeps the view for a drop.
    var stageLayout: StageLayout? { checking ? nil : lastLayout }

    var lastLayout: StageLayout? {
        guard mode == .edit, let r = reel, let k = drawn(selection) else { return nil }
        let key = LayoutKey(reel: ObjectIdentifier(r), scene: k, t: playHead)
        if let c = layoutCache, c.key == key { return c.layout }
        let l = r.layout(scene: k, t: playHead, pans: true)
        layoutCache = (key, l)
        return l
    }

    /// The chosen piece's or actor's box on the stage, when it is drawn.
    var chosenBox: StageLayout.Box? {
        if let n = actor { return stageLayout?.box(.actor(n)) }
        return piece.flatMap { stageLayout?.box($0) }
    }

    /// A click on the stage at `u` (fractions of the picture): the topmost piece there is chosen, or none.
    func pick(at u: CGPoint) {
        guard mode == .edit, !checking else { return }
        commitText()
        if goTo != nil, actor != nil { goTo(at: u); return }
        bar = nil
        guard let l = stageLayout else { piece = nil; actor = nil; syncPieceText(); return }
        let w = l.world(unit: u)
        switch l.hit(w, slop: l.viewBox.width / 300) {      // about four pixels of a stage some 1200 wide, at any zoom
        case .piece(let k)?: piece = k
        case .actor(let n)?: actor = n
        case nil: piece = nil; actor = nil
        }
        syncPieceText()
        stageNote = nil
    }

    /// A drawing dropped on the stage at `u` (fractions of the picture), or put on it with Add to Stage (`u` nil): it
    /// stands with its middle at the point and its foot on the band there (StageBands.place). With no picture yet (a
    /// scene that isn't drawn), it goes in the middle of the view, on the frame's main band.
    func drop(_ d: CatalogueDrawing, at u: CGPoint?, asPiece: Bool = false) {
        guard mode == .edit, let draft, draft.scenes.indices.contains(selection) else { return }
        commitText()
        if let r = reel, let k = drawn(selection), playHead < r.lead(scene: k) {
            stageNote = "Move the play head past the scene's card to put things on the stage."
            return
        }
        let frame = sceneFrame
        let recipe = CatalogueBrowser.readRecipe(d.file)
        let width = recipe.map { HouseReel.width($0, variant: nil) } ?? 0
        var foot: CGPoint
        if let u, let l = lastLayout {
            foot = l.world(unit: u)
        } else if let l = lastLayout {
            foot = CGPoint(x: l.viewBox.midX, y: StageBands.main(frame: frame))
        } else {
            foot = CGPoint(x: 900, y: StageBands.main(frame: frame))
        }
        if u == nil { foot.y = StageBands.main(frame: frame) }
        foot.y = StageBands.place(frame: frame, y: foot.y)
        let at = selection
        if !asPiece, MakerLibrary.isActor(d) {
            let vehicle = d.shape == "vehicle" || (recipe?.isVehicle ?? false)
            let (y, note) = vehicle ? vehicleY(foot.y, name: d.name) : (foot.y, nil)
            guard var nd = self.draft, let n = nd.addActor(at, use: d.drawingID, x: Double(foot.x - width / 2), y: Double(y)) else { return }
            stageNote = note
            document?.apply(nd, "Add \(d.name)", piece: .actor(n))
            return
        }
        let x = Double(foot.x - width / 2), y = Double(foot.y)
        guard var nd = self.draft, let k = nd.addPiece(at, use: d.drawingID, x: x, y: y) else { return }
        stageNote = nil
        document?.apply(nd, "Add \(d.name)", piece: .index(k))
    }

    func addToStage(_ d: CatalogueDrawing) { drop(d, at: nil) }

    /// The chosen piece dragged by `delta` (fractions of the picture): one edit at the end of the drag. Its new foot
    /// goes on the band there; a piece standing `on` another moves only along.
    func dragChosen(by delta: CGSize) {
        if actor != nil { dragActor(by: delta); return }
        guard mode == .edit, let k = piece, let p = chosenPiece, let l = stageLayout, let box = l.box(k) else { return }
        commitText()
        let a = l.world(unit: .zero), b = l.world(unit: CGPoint(x: delta.width, y: delta.height))
        let dx = b.x - a.x, dy = b.y - a.y
        guard abs(dx) >= 0.5 || abs(dy) >= 0.5 else { return }
        let x = (p.x ?? Double(box.rect.minX)) + Double(dx)
        let y: Double? = p.on != nil ? nil : Double(StageBands.place(frame: sceneFrame, y: CGFloat(p.y ?? Double(box.ground)) + dy))
        pieceEdit("Move Piece") { $0.movePiece(self.selection, k, x: x, y: y) }
    }

    /// The arrow keys: the chosen piece moves `dx`, `dy` house units, exactly (no band is applied); a piece standing
    /// `on` another moves only along.
    func nudge(dx: Double, dy: Double) {
        if actor != nil { nudgeActor(dx: dx, dy: dy); return }
        guard mode == .edit, let k = piece, let p = chosenPiece, p.x != nil else { return }
        commitText()
        let y: Double? = p.on != nil || p.y == nil ? nil : p.y! + dy
        if dx == 0 && y == nil { return }
        pieceEdit("Nudge Piece") { $0.movePiece(self.selection, k, x: p.x! + dx, y: y) }
    }

    /// Delete: the chosen piece goes.
    func deleteChosen() {
        if word != nil { deleteWord(); return }        // a chosen item of the words and camera rows
        if bar != nil { deleteBar(); return }          // a chosen bar of the timeline goes, not its actor
        if actor != nil { deleteActor(); return }
        guard mode == .edit, let k = piece else { return }
        commitText()
        guard var d = draft, d.removePiece(selection, k) else { return }
        document?.apply(d, "Delete Piece", piece: PieceChoice.none)
    }

    /// One field of the chosen piece, from the inspector (nil removes it).
    func setChosen(_ key: String, _ v: ReelSource.Value?, _ name: String) {
        guard let k = piece else { return }
        commitText()
        pieceEdit(name) { $0.setPiece(self.selection, k, key, v) }
    }

    /// The chosen piece onto band `b` (the inspector's Band menu).
    func setBand(_ b: StageBand) {
        guard let k = piece, let p = chosenPiece, p.on == nil else { return }
        let y = Double(StageBands.y(moving: CGFloat(p.y ?? Double(chosenBox?.ground ?? 0)), to: b))
        commitText()
        pieceEdit("Change Band") { $0.setPiece(self.selection, k, "y", .int(Int(y.rounded()))) }
    }

    /// Stand on another piece (`on`, by id), or on its own `y` again: leaving `on` gives the piece the y it stood at.
    func setStandOn(_ id: String?) {
        guard let k = piece, let p = chosenPiece, p.on != id else { return }
        commitText()
        let ground = chosenBox.map { Double($0.ground) } ?? p.y
        pieceEdit(id == nil ? "Stand on the Ground" : "Stand on \(id!)") { d in
            var ok = d.setPiece(self.selection, k, "on", id.map { .string($0) })
            if id == nil, p.y == nil, let g = ground { ok = d.setPiece(self.selection, k, "y", .int(Int(g.rounded()))) || ok }
            return ok
        }
    }

    private func pieceEdit(_ name: String, _ change: (inout ReelDraft) -> Bool) {
        guard var d = draft, change(&d) else { return }
        document?.apply(d, name, piece: .keep)
    }

    /// The scene and piece a check line names, chosen (Edit).
    func selectProblemPiece(_ line: String) -> Bool {
        guard let (s, k) = draft?.piece(forProblem: line) else { return false }
        commitText()
        mode = .edit
        choose(s)
        piece = k
        syncPieceText()
        return true
    }
}

struct LayoutKey: Equatable { let reel: ObjectIdentifier; let scene: Int; let t: Double }

/// Which piece or actor is chosen after an edit.
enum PieceChoice { case keep, none, index(Int), actor(String) }

// MARK: the stage's overlay and gestures

/// Over the stage picture: the selection outline (the window's own drawing, never the picture's), click to choose,
/// drag to move, and drops from the library.
struct StageOverlay: View {
    @ObservedObject var model: ReelMakerModel
    let size: CGSize
    /// A press on the stage: the window gives the stage the keyboard, so the arrows and Delete act on the piece.
    var pressed: () -> Void = {}
    @State private var dragging: CGSize? = nil
    /// True while the pointer is down; a gesture the system cancels (the window losing focus) resets it, and the drag.
    @GestureState private var down = false
    @State private var dropTarget = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.contentShape(Rectangle())
            if let box = model.chosenBox, let l = model.stageLayout {
                let r = l.unit(world: box.rect)
                let off = dragging ?? .zero
                let frame = CGRect(x: (r.minX + off.width) * size.width, y: (r.minY + off.height) * size.height,
                                   width: r.width * size.width, height: r.height * size.height).insetBy(dx: -3, dy: -3)
                SelectionOutline()
                    .frame(width: max(8, frame.width), height: max(8, frame.height))
                    .offset(x: frame.minX, y: frame.minY)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            if model.goTo != nil, let l = model.stageLayout {
                GoToOverlay(model: model, layout: l, size: size)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            if dropTarget {
                RoundedRectangle(cornerRadius: 2).strokeBorder(Color.accentColor, lineWidth: 3).allowsHitTesting(false)
            }
        }
        .frame(width: size.width, height: size.height)
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .local)
                .updating($down) { _, s, _ in s = true }
                .onChanged { g in
                    guard model.mode == .edit else { return }
                    if dragging == nil {
                        pressed()
                        model.pick(at: unit(g.startLocation))
                        dragging = .zero
                    }
                    if (model.piece != nil || model.actor != nil) && model.goTo == nil {
                        dragging = CGSize(width: g.translation.width / size.width, height: g.translation.height / size.height)
                    }
                }
                .onEnded { g in
                    defer { dragging = nil }
                    guard model.mode == .edit, model.piece != nil || model.actor != nil, model.goTo == nil else { return }
                    if hypot(g.translation.width, g.translation.height) >= 3 {
                        model.dragChosen(by: CGSize(width: g.translation.width / size.width, height: g.translation.height / size.height))
                    }
                }
        )
        .onChange(of: down) { _, d in if !d { dragging = nil } }
        .dropDestination(for: String.self) { items, loc in
            guard model.mode == .edit, let s = items.first, let d = MakerLibrary.shared.drawing(dragged: s) else { return false }
            model.drop(d, at: unit(loc))
            return true
        } isTargeted: { dropTarget = $0 && model.mode == .edit }
    }

    private func unit(_ p: CGPoint) -> CGPoint {
        CGPoint(x: size.width > 0 ? p.x / size.width : 0, y: size.height > 0 ? p.y / size.height : 0)
    }
}

/// The chosen piece's outline: the accent colour over a light line, so it shows on any ground, with handles at the
/// corners so it isn't told by colour alone.
struct SelectionOutline: View {
    var body: some View {
        ZStack {
            Rectangle().stroke(Color.white.opacity(0.9), lineWidth: 4)
            Rectangle().stroke(Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [6, 3]))
            GeometryReader { g in
                ForEach(0..<4, id: \.self) { i in
                    Rectangle()
                        .fill(Color.accentColor)
                        .overlay(Rectangle().stroke(Color.white, lineWidth: 1))
                        .frame(width: 7, height: 7)
                        .position(x: i % 2 == 0 ? 0 : g.size.width, y: i < 2 ? 0 : g.size.height)
                }
            }
        }
    }
}

// MARK: the inspector

struct PieceInspector: View {
    @ObservedObject var model: ReelMakerModel
    var focus: FocusState<ReelMakerView.Field?>.Binding

    private static let number: FloatingPointFormatStyle<Double> = .number.grouping(.never).precision(.fractionLength(0...6))

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Inspector").font(.headline).padding(.horizontal, 12).padding(.top, 12).padding(.bottom, 6)
            Divider()
            if model.mode == .play {
                note("Switch to Edit to change the scene.")
            } else if let p = model.chosenPiece {
                ScrollView { form(p).padding(12) }
            } else {
                WordsInspector(model: model, note: model.scenePieces.isEmpty && model.sceneActors.isEmpty
                     ? "This scene has nothing in it yet. Drag a drawing from the library onto the stage."
                     : "Click a piece or a person on the stage to see its details here, or drag a drawing from the library onto the stage.")
            }
        }
        .accessibilityIdentifier("maker.inspector")
    }

    private func note(_ s: String) -> some View {
        Text(s).foregroundStyle(.secondary).padding(12).frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func form(_ p: ReelDraft.Piece) -> some View {
        let use = p.use ?? ""
        let recipe = model.reel?.recipe(use)
        let drawingName = MakerLibrary.shared.drawing(id: use)?.name ?? recipe?.name ?? use
        let earlier = model.scenePieces.prefix(p.index).compactMap(\.id)
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(drawingName.isEmpty ? "A piece" : drawingName).font(.title3.weight(.semibold))
                Text(use).font(.caption.monospaced()).foregroundStyle(.secondary).textSelection(.enabled)
                if model.chosenBox == nil && !model.checking {
                    Label("Not drawn: the check below says why.", systemImage: "exclamationmark.triangle")
                        .font(.caption)
                }
                if let l = MakerLibrary.shared.licences[use] {
                    Label("Licensed (\u{201C}\(l)\u{201D}): a reel that uses it can't be exported as a web page or shared.", systemImage: "c.circle")
                        .font(.caption)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !p.isObject {
                Text("This entry isn't a block of fields, so the reel maker can only delete it.").foregroundStyle(.secondary)
            } else {
                row("Name") {
                    TextField("None", text: $model.pieceIDText)
                        .textFieldStyle(.roundedBorder)
                        .focused(focus, equals: .pieceID)
                        .onSubmit { model.commitText() }
                        .help("The piece's id: actors and the camera name a piece by it")
                        .accessibilityIdentifier("maker.piece.id")
                }
                let boards = recipe?.signBoards?.count ?? 0
                ForEach(0..<max(boards, p.sign.count), id: \.self) { b in
                    row(b == 0 ? "Sign" : "Sign \(b + 1)") {
                        TextField(b < boards ? "Blank" : "(no board)", text: Binding(
                            get: { b < model.signTexts.count ? model.signTexts[b] : "" },
                            set: { v in
                                while model.signTexts.count <= b { model.signTexts.append("") }
                                model.signTexts[b] = v
                            }))
                            .textFieldStyle(.roundedBorder)
                            .focused(focus, equals: .sign(b))
                            .onSubmit { model.commitText() }
                            .help(b < boards ? "The words on this sign board, lettered in Courier Prime on one line (at most \(HouseSign.maxCharacters) characters)"
                                             : "The drawing has no board for these words, so they aren't drawn")
                            .accessibilityIdentifier("maker.piece.sign.\(b)")
                    }
                }
                let variants = recipe.map(HouseReel.variants) ?? []
                row("Look") {
                    Picker("Look", selection: Binding(get: { p.variant ?? "" },
                                                      set: { model.setChosen("variant", $0.isEmpty ? nil : .string($0), "Change Look") })) {
                        Text("Plain").tag("")
                        ForEach(variants, id: \.self) { Text($0).tag($0) }
                        if let v = p.variant, !variants.contains(v) { Text("\(v) (not in the drawing)").tag(v) }
                    }
                    .labelsHidden()
                    .disabled(variants.isEmpty && p.variant == nil)
                    .accessibilityIdentifier("maker.piece.variant")
                }
                row("X") {
                    numberField("X", p.x, "Change Position") { model.setChosen("x", .int(ReelDraft.unit($0)), "Change Position") }
                        .accessibilityIdentifier("maker.piece.x")
                }
                if p.on == nil {
                    row("Y") {
                        numberField("Y", p.y, "Change Position") { model.setChosen("y", .int(ReelDraft.unit($0)), "Change Position") }
                            .accessibilityIdentifier("maker.piece.y")
                    }
                    row("Band") {
                        let ground = CGFloat(p.y ?? Double(model.chosenBox?.ground ?? 0))
                        let now = StageBands.band(frame: model.sceneFrame, y: ground)
                        Picker("Band", selection: Binding(get: { now.name },
                                                          set: { n in if let b = StageBands.bands(frame: model.sceneFrame).first(where: { $0.name == n }) { model.setBand(b) } })) {
                            ForEach(StageBands.bands(frame: model.sceneFrame), id: \.name) { b in Text(Self.bandTitle(b, frame: model.sceneFrame)).tag(b.name) }
                        }
                        .labelsHidden()
                        .accessibilityIdentifier("maker.piece.band")
                    }
                }
                row("Stands on") {
                    Picker("Stands on", selection: Binding(get: { p.on ?? "" }, set: { model.setStandOn($0.isEmpty ? nil : $0) })) {
                        Text("The ground").tag("")
                        ForEach(earlier, id: \.self) { Text($0).tag($0) }
                        if let o = p.on, !earlier.contains(o) { Text("\(o) (not a piece before it)").tag(o) }
                    }
                    .labelsHidden()
                    .disabled(earlier.isEmpty && p.on == nil)
                    .help("Stand on top of a named piece that comes before this one in the scene")
                    .accessibilityIdentifier("maker.piece.on")
                }
                if p.on != nil {
                    row("Sink") {
                        numberField("2", p.sink, "Change Sink") { model.setChosen("sink", .double($0), "Change Sink") }
                            .help("How far it sinks into what it stands on (2 when not given)")
                    }
                }
                row("Layer") {
                    HStack {
                        numberField("0", p.layer, "Change Layer") { model.setChosen("layer", .double($0), "Change Layer") }
                        Stepper("Layer", onIncrement: { model.setChosen("layer", .double((p.layer ?? 0) + 1), "Change Layer") },
                                onDecrement: { model.setChosen("layer", .double((p.layer ?? 0) - 1), "Change Layer") })
                            .labelsHidden()
                    }
                    .help("A higher layer is drawn over a lower one, wherever it stands")
                    .accessibilityIdentifier("maker.piece.layer")
                }
                row("Size") {
                    numberField("1", p.scale, "Change Size") { v in
                        guard v >= 0.001, v <= 100 else { NSSound.beep(); return }
                        model.setChosen("scale", v == 1 ? nil : .double(v), "Change Size")
                    }
                    .help("1 is the drawing's own size")
                    .accessibilityIdentifier("maker.piece.scale")
                }
                row("Lean") {
                    numberField("0", p.lean, "Change Lean") { model.setChosen("lean", $0 == 0 ? nil : .double($0), "Change Lean") }
                        .help("Degrees the whole drawing turns about its foot, as a ladder leans on a wall")
                }
                Toggle("Flip: face the other way", isOn: Binding(get: { p.flip }, set: { model.setChosen("flip", .bool($0), $0 ? "Flip Piece" : "Unflip Piece") }))
                    .accessibilityIdentifier("maker.piece.flip")
                Toggle("Glow at night", isOn: Binding(get: { p.glow }, set: { model.setChosen("glow", .bool($0), "Change Glow") }))
                Toggle("Solid: walkers go around it", isOn: Binding(get: { p.solid }, set: { model.setChosen("solid", .bool($0), "Change Solid") }))
                if !p.keptKeys.isEmpty {
                    Text("Also kept as written: \(p.keptKeys.joined(separator: ", ")).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Button(role: .destructive) { model.deleteChosen() } label: { Label("Delete Piece", systemImage: "trash") }
                .accessibilityIdentifier("maker.piece.delete")
        }
    }

    private func row<C: View>(_ label: String, @ViewBuilder _ content: () -> C) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label).frame(width: 70, alignment: .trailing).foregroundStyle(.secondary)
            content().frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// A number field that makes one edit when it is committed (Return, or leaving the field). A value that shows the
    /// same as the one written (a hand-written 0.12345 shown as 0.12345) is no edit, and one beyond the numbers a
    /// scene may hold (±100000) is refused with a beep.
    private func numberField(_ prompt: String, _ value: Double?, _ name: String, _ set: @escaping (Double) -> Void) -> some View {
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

    static func bandTitle(_ b: StageBand, frame: String) -> String {
        switch b.name {
        case "back": return frame == "room" ? "Against the wall" : "Back line (the row)"
        case "walk": return "Sidewalk"
        case "kerb": return "Kerb"
        case "road": return "Road"
        case "wall": return "On the wall"
        case "floor": return "Floor"
        case "far": return "Far (horizon)"
        case "ground": return "Ground"
        case "near": return "Near"
        default: return b.name.capitalized
        }
    }
}
