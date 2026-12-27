import SwiftUI
import AppKit
import UniformTypeIdentifiers
import StageCore

// The reel maker's window (RM1, D-0061): File ▸ New Reel and File ▸ Open in Reel Maker… make a document window for a
// house reel. It shows the scene list, the selected scene drawn by StageCore at a play head, Edit and Play, the
// scene-level edits (each undoable), and the live check under the stage. The `.reel` file is the source: an untouched
// reel saves as the same bytes, and an edit rewrites only what it changes (ReelDraft). The window uses AppKit's
// document architecture (NSDocument), which gives Save, Save As, Revert, the edited dot, Open Recent and window
// restoration. The player's File ▸ Open…, Finder, the Dock and drops still go to the player and the shelf.

/// The document controller: it makes reel maker documents for the reel type, and nothing at launch. Created first
/// thing in StagedApp.init, so it is `NSDocumentController.shared`.
final class ReelDocumentController: NSDocumentController {
    override var documentClassNames: [String] { [NSStringFromClass(ReelMakerDocument.self)] }
    override var defaultType: String? { reelType.identifier }
    override func documentClass(forType typeName: String) -> AnyClass? {
        UTType(typeName)?.conforms(to: reelType) == true ? ReelMakerDocument.self : nil
    }
    /// A `.reel` file is the reel type, whatever case the system spells its identifier in.
    override func typeForContents(of url: URL) throws -> String {
        url.pathExtension.lowercased() == "reel" ? reelType.identifier : try super.typeForContents(of: url)
    }
    /// Whether an open was asked of the reel maker (File ▸ Open in Reel Maker…, or a Debug launch argument). Any other
    /// open that reaches the document controller (Finder, the Dock, a command-line path) goes where it always went:
    /// the player and the shelf, through `openAnyFile`.
    var openingInMaker = false

    /// File ▸ Open in Reel Maker…: the maker's own panel (reel files only), then each file through `openInMaker`, so
    /// the open never depends on when AppKit's own panel hands its files over.
    override func openDocument(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [reelType]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.message = "Choose a house reel to edit. To play a reel, use File ▸ Open…"
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            openInMaker(url) { _, error in if let error { NSApp.presentError(error) } }
        }
    }

    /// Opens a reel in the reel maker.
    func openInMaker(_ url: URL, completion: @escaping (NSDocument?, Error?) -> Void) {
        openingInMaker = true
        openDocument(withContentsOf: url, display: true) { doc, _, error in completion(doc, error) }
        openingInMaker = false
    }

    override func openDocument(withContentsOf url: URL, display displayDocument: Bool,
                               completionHandler: @escaping (NSDocument?, Bool, Error?) -> Void) {
        guard openingInMaker else {
            // a path given as a launch argument (`--log <file>`, `--reel <file>`) is not a file to open: with a document
            // class registered, AppKit would hand it here, which it never did before the reel maker
            if CommandLine.arguments.dropFirst().contains(where: { URL(fileURLWithPath: $0).standardizedFileURL == url.standardizedFileURL }) {
                completionHandler(nil, false, nil)
                return
            }
            debugLog("open: \(url.lastPathComponent) goes to the player, not the reel maker")
            openAnyFile(url, player, "open")
            completionHandler(nil, false, nil)
            return
        }
        super.openDocument(withContentsOf: url, display: displayDocument, completionHandler: completionHandler)
    }

}

final class ReelMakerDocument: NSDocument {
    override class var readableTypes: [String] { [reelType.identifier] }
    override class var writableTypes: [String] { [reelType.identifier] }
    override class func isNativeType(_ type: String) -> Bool { UTType(type)?.conforms(to: reelType) == true }
    /// The classic Save (the edited dot, Save asks first): a reel is a file people write by hand too.
    override class var autosavesInPlace: Bool { false }

    let model = ReelMakerModel()
    /// A reel that sits inside a reel pack or the app: it opens, but saving makes a copy, so the pack never changes.
    private(set) var protectedName: String? = nil

    override init() {
        super.init()
        model.document = self
    }

    /// A new reel's text.
    func startNew() {
        model.load(ReelDraft.newReel(), reelDir: FileManager.default.temporaryDirectory)
    }

    override func makeWindowControllers() {
        if model.draft == nil { startNew() }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1480, height: 900),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: ReelMakerView(model: model))
        window.minSize = NSSize(width: 1200, height: 720)
        window.identifier = NSUserInterfaceItemIdentifier("reelMaker")
        // a saved reel's window comes back at the next launch; a new one, or a pack's reel saved as a copy, doesn't
        window.isRestorable = fileURL != nil && protectedName == nil
        window.center()
        let wc = NSWindowController(window: window)
        wc.shouldCascadeWindows = true
        addWindowController(wc)
    }

    private var readingDir: URL? = nil

    override func read(from url: URL, ofType typeName: String) throws {
        readingDir = url.deletingLastPathComponent()
        try super.read(from: url, ofType: typeName)
        if !Self.isProtected(url) { Remembered.noteMakerReel(url) }     // a removed pack's stock stays if this reel uses it (D-0070)
        if Self.isProtected(url) {
            protectedName = url.lastPathComponent
            // no file to save over: Save asks where to put a copy, and the copy can't be mistaken for the pack's
            DispatchQueue.main.async {
                self.fileURL = nil
                self.model.protectedNote = true
                for wc in self.windowControllers { wc.window?.isRestorable = false; wc.synchronizeWindowTitleWithDocumentName() }
            }
        }
    }

    override func read(from data: Data, ofType typeName: String) throws {
        let draft: ReelDraft
        do { draft = try ReelDraft(data: data) } catch let e as ReelDraft.NotEditable {
            throw NSError(domain: "Staged.ReelMaker", code: 1, userInfo: [NSLocalizedDescriptionKey: "The reel maker can't edit this file.",
                                                                       NSLocalizedRecoverySuggestionErrorKey: e.message])
        }
        model.load(draft, reelDir: readingDir ?? FileManager.default.temporaryDirectory, original: data)
        debugLog("maker: opened \(fileURL?.lastPathComponent ?? "a reel"), \(draft.scenes.count) scenes\(protectedName == nil ? "" : " (in a pack or the app: saves a copy)")")
    }

    override func data(ofType typeName: String) throws -> Data {
        guard let d = model.draft else { throw NSError(domain: "Staged.ReelMaker", code: 2) }
        // untouched: the bytes that were read, exactly
        if let o = model.original, o == d.data { return o }     // the same bytes, by construction; kept as the guarantee
        return d.data
    }

    override var displayName: String! {
        get { protectedName.map { ($0 as NSString).deletingPathExtension + " (copy)" } ?? super.displayName }
        set { super.displayName = newValue }
    }

    override func save(to url: URL, ofType typeName: String, for saveOperation: NSDocument.SaveOperationType,
                       completionHandler: @escaping (Error?) -> Void) {
        model.commitText()                                   // a title or name typed without Return is saved too
        super.save(to: url, ofType: typeName, for: saveOperation) { [weak self] error in
            if error == nil, let self, saveOperation != .autosaveElsewhereOperation {
                self.protectedName = nil
                self.model.saved(at: url)
                debugLog("maker: saved \(url.lastPathComponent)")
            }
            completionHandler(error)
        }
    }

    override func canClose(withDelegate delegate: Any, shouldClose shouldCloseSelector: Selector?, contextInfo: UnsafeMutableRawPointer?) {
        model.commitText()                                   // so closing asks to save a title typed without Return
        super.canClose(withDelegate: delegate, shouldClose: shouldCloseSelector, contextInfo: contextInfo)
    }

    /// Inside a reel pack (`.stagedreel`) or the app itself: saved only as a copy (ReelDraft.savesAsCopy).
    static func isProtected(_ url: URL) -> Bool { ReelDraft.savesAsCopy(url, appBundle: Bundle.main.bundleURL) }

    /// An edit: the new draft goes in, and undo puts the old one back, with the scene and piece that were chosen.
    func apply(_ new: ReelDraft, _ name: String, select: Int? = nil, piece: PieceChoice = .keep) {
        guard let old = model.draft, new != old else { return }
        let oldSelection = model.selection
        let oldPiece: PieceChoice = model.piece.map { .index($0) } ?? model.actor.map { .actor($0) } ?? .none
        undoManager?.registerUndo(withTarget: self) { doc in doc.apply(old, name, select: oldSelection, piece: oldPiece) }   // redo, likewise
        undoManager?.setActionName(name)
        model.replace(new, select: select, piece: piece)
        debugLog("maker: \(name.lowercased())")
    }
}

/// One window's state: the draft, the scene chosen, Edit or Play, the play head, and the latest check.
final class ReelMakerModel: ObservableObject {
    weak var document: ReelMakerDocument?
    @Published private(set) var draft: ReelDraft? = nil
    private(set) var original: Data? = nil
    @Published private(set) var selection: Int = 0
    /// The reel's title and the chosen scene's name as typed; they become an edit on Return, when the field loses
    /// focus, and before a save, a close, another scene or any other edit.
    @Published var titleText = ""
    @Published var sceneNameText = ""
    private var sceneNameIndex = 0
    /// The chosen piece of the chosen scene (RM2), by its place in the scene's `pieces`; its name as typed.
    @Published var piece: Int? = nil { didSet { if piece != nil, actor != nil { actor = nil }; if piece != nil, word != nil { word = nil } } }
    @Published var pieceIDText = ""
    private var pieceIDTarget: (scene: Int, piece: Int)? = nil
    /// The chosen piece's sign words as typed, board by board (SG1); an edit on Return or leaving the field, as the name.
    @Published var signTexts: [String] = []
    private var signTarget: (scene: Int, piece: Int)? = nil
    /// The chosen actor of the chosen scene (RM3), by name; never at the same time as a piece. Its name as typed.
    @Published var actor: String? = nil { didSet { if actor != nil, piece != nil { piece = nil }; if actor != nil, word != nil { word = nil }; if actor != oldValue { goTo = nil; bar = nil } } }
    /// The chosen bar of the timeline (RM4): an action of the chosen actor, by its place in the scene's `actions`.
    @Published var bar: Int? = nil { didSet { if bar != nil, word != nil { word = nil } } }
    /// The chosen item of the timeline's words and camera rows (RM5a): never at the same time as a piece, an actor or a
    /// bar. Choosing one of those lets it go.
    @Published var word: TimelineItem.What? = nil {
        didSet {
            guard word != nil else { return }
            if piece != nil { piece = nil }
            if actor != nil { actor = nil }
            if bar != nil { bar = nil }
        }
    }
    /// Which tab the inspector shows when nothing else is chosen: the scene's words and camera, or the reel's.
    enum InspectorTab: String { case scene, reel }
    @Published var inspectorTab: InspectorTab = .scene
    /// A caption from the timeline's add menu, waiting for its words: the scene time it will start at.
    @Published var captionPrompt: Double? = nil
    /// The camera's "Use Numbers" asks first.
    @Published var confirmNumbers = false
    /// The inspector's typed fields that hold text of their own (RM5a): each turns its text into an edit when the
    /// model commits text (before a save, a close, another scene or any other edit).
    var pendingCommits: [String: (token: UUID, run: () -> Void)] = [:]
    private var committingFields = false
    /// The timeline's zoom, in points a second; nil fits the scene to the panel's width.
    @Published var timelineZoom: Double? = nil
    /// A say or think from the timeline's add menu, waiting for its words.
    @Published var textPrompt: TimedAdd? = nil
    /// The chosen scene's timeline, kept for the draft and the check it was made from.
    var timelineCache: (scene: Int, reel: ObjectIdentifier, revision: Int, timeline: SceneTimeline)? = nil
    /// Counts the drafts this window has held (each load, edit, undo and redo), so a timeline is made once for each.
    private(set) var draftRevision = 0
    @Published var actorNameText = ""
    private var actorNameTarget: (scene: Int, name: String)? = nil
    /// "Go to" (RM3): while on, a click on the stage gives the chosen actor somewhere to go (a new action at the end of
    /// its list), or, with `retarget`, changes where one of its actions goes.
    @Published var goTo: GoTo? = nil
    /// A line under the stage when a drop can't be done there.
    @Published var stageNote: String? = nil
    /// The stage's layout, kept for the reel, scene and play head it was made for.
    var layoutCache: (key: LayoutKey, layout: StageLayout?)? = nil
    enum Mode: String { case edit, play }
    @Published var mode: Mode = .edit { didSet { if mode != oldValue { modeChanged() } } }
    /// The play head within the selected scene (Edit), in seconds.
    @Published var playHead: Double = 0
    /// The reel as the check last opened it, drawn by StageCore; nil until the first check or when it won't open.
    @Published private(set) var reel: HouseReel? = nil
    @Published private(set) var problems: [String] = []
    @Published private(set) var fallbacks: [String] = []
    @Published private(set) var notes: [String] = []
    @Published private(set) var checking = false
    /// The reel sits in a reel pack or the app: Save makes a copy.
    @Published var protectedNote = false
    /// Play: the clock across the reel's drawn scenes, as the player keeps it.
    @Published private(set) var playing = false
    private var playBase: Double = 0
    private var playStart: Date? = nil
    private(set) var reelDir: URL = FileManager.default.temporaryDirectory
    private let checks = ReelCheckQueue()

    func load(_ d: ReelDraft, reelDir: URL, original: Data? = nil) {
        self.reelDir = reelDir
        self.original = original
        draft = d
        draftRevision += 1
        selection = 0
        piece = nil
        actor = nil
        word = nil
        playHead = 0
        syncText()
        recheck()
    }

    private func syncText() {
        titleText = draft?.title ?? ""
        sceneNameIndex = selection
        sceneNameText = draft.flatMap { $0.scenes.indices.contains(selection) ? $0.scenes[selection].title : nil } ?? ""
        syncPieceText()
    }

    func syncPieceText() {
        pieceIDTarget = piece.map { (selection, $0) }
        pieceIDText = chosenPiece?.id ?? ""
        signTarget = piece.map { (selection, $0) }
        signTexts = chosenPiece?.sign ?? []
        actorNameTarget = actor.map { (selection, $0) }
        actorNameText = actor ?? ""
    }

    /// Sign words without the blank boards at the end, to tell whether typing changed anything.
    static func trimmed(_ w: [String]) -> [String] {
        var w = w
        while let last = w.last, last.isEmpty { w.removeLast() }
        return w
    }

    /// Turns typed text into edits (two, each undoable, when both changed).
    func commitText() {
        if !committingFields {
            committingFields = true
            for c in Array(pendingCommits.values) { c.run() }
            committingFields = false
        }
        guard let d = draft else { return }
        let title = titleText, name = sceneNameText, at = sceneNameIndex
        if title != d.title { editNow("Change Reel Title") { $0.setTitle(title) } }
        if let d2 = draft, d2.scenes.indices.contains(at), name != d2.scenes[at].title {
            editNow("Rename Scene") { $0.setSceneTitle(at, name) }
        }
        if let (s, k) = pieceIDTarget, let p = draft?.piece(s, k), p.isObject, pieceIDText != (p.id ?? "") {
            let id = pieceIDText
            editNow("Rename Piece") { $0.renamePiece(s, k, to: id) }
        }
        if let (s, k) = signTarget, let p = draft?.piece(s, k), p.isObject, Self.trimmed(signTexts) != Self.trimmed(p.sign) {
            let words = signTexts
            editNow("Change Sign") { $0.setSign(s, k, words) }
        }
        if let (s, n) = actorNameTarget, draft?.actor(s, n) != nil, actorNameText != n {
            let new = actorNameText
            if let d = draft, !d.canRename(s, n, to: new) { NSSound.beep() }
            else { editNow("Rename Actor", piece: s == selection ? .actor(new) : .keep) { $0.renameActor(s, n, to: new) } }
        }
        syncText()
    }

    /// Chooses a scene (the list, a problem, Play following the reel), keeping what was typed for the last one.
    func choose(_ i: Int) {
        guard i != selection else { return }
        commitText()
        selection = i
        piece = nil
        actor = nil
        word = nil
        stageNote = nil
        playHead = 0
        syncText()
    }

    func replace(_ d: ReelDraft, select: Int?, piece choice: PieceChoice = .none) {
        let before = selection, old = draft
        // an action chosen for retargeting is named by its place in the list: any change to the list (an undo, a
        // removal) lets it go, so a click never retargets another action
        // an action waiting for a click holds the row as it was: any change to the text lets it go
        if goTo?.insert != nil, old != d { goTo = nil }
        if goTo?.retarget != nil, let old, old.actions(selection) != d.actions(selection) { goTo = GoTo() }
        draft = d
        draftRevision += 1
        if let s = select { selection = s }
        selection = min(max(0, selection), max(0, d.scenes.count - 1))
        switch choice {
        case .keep: if selection != before { piece = nil; actor = nil }
        case .none: piece = nil; actor = nil
        case .index(let k): piece = k
        case .actor(let n): actor = n
        }
        if selection != before || (word != nil && !wordStillThere(old, before, d)) { word = nil }
        if let k = piece, d.piece(selection, k) == nil { piece = nil }
        if let n = actor, d.actor(selection, n) == nil { actor = nil }
        // a chosen bar is named by its place in the list: any change to the list lets it go (an edit from the timeline
        // chooses its bar again after this)
        if bar != nil, selection != before || old?.actions(selection) != d.actions(selection) { bar = nil }
        if let g = goTo, let k = g.retarget, !d.actions(selection).indices.contains(k) { goTo = GoTo() }
        syncText()
        recheck()
    }

    /// After a save: a `catalogue` key is now read beside the new file.
    func saved(at url: URL) {
        let dir = url.deletingLastPathComponent()
        Remembered.noteMakerReel(url)
        protectedNote = false
        if dir != reelDir { reelDir = dir; recheck() }
        original = draft?.data
    }

    func recheck() {
        guard let d = draft else { return }
        checking = true
        checks.submit(d.data, reelDir: reelDir) { [weak self] r in
            guard let self else { return }
            self.reel = r.reel
            self.layoutCache = nil          // a new reel: never match a layout kept for an old one
            self.problems = r.problems
            self.fallbacks = r.fallbacks
            self.notes = r.notes
            self.checking = false
            self.playHead = min(self.playHead, self.sceneLength(self.selection))
            debugLog("maker: check \(r.generation): \(r.problems.count) problems, \(r.fallbacks.count) fallbacks, \(r.notes.count) notes")
        }
    }

    // MARK: the reel as drawn

    /// The drawn scene that is draft scene i (the engine leaves out a scene it can't draw), by id.
    func drawn(_ i: Int) -> Int? {
        guard let d = draft, d.scenes.indices.contains(i), let r = reel else { return nil }
        return r.sceneIDs.firstIndex(of: d.scenes[i].id)
    }

    /// Seconds draft scene i takes, as the player times it (at least 1); 0 when it isn't drawn.
    func sceneLength(_ i: Int) -> Double {
        guard let k = drawn(i), let r = reel else { return 0 }
        return max(1, r.duration(scene: k))
    }

    /// The player's timeline over the drawn scenes.
    var timeline: StageTimeline {
        guard let r = reel else { return StageTimeline(durations: []) }
        return StageTimeline(durations: (0..<r.sceneCount).map { max(1, r.duration(scene: $0)) })
    }

    /// The frame on the stage now: Edit draws the selected scene at the play head; Play draws the reel's clock, the
    /// way the player does (StageRunner draws a house reel through the same `image(scene:t:width:pans:)`).
    func frame(at date: Date, width: Int?) -> CGImage? {
        guard let r = reel else { return nil }
        let w = CGFloat(width ?? 1280)
        if mode == .play {
            let tl = timeline
            guard tl.count > 0 else { return nil }
            let c = clock(date)
            let k = tl.index(at: c)
            return r.image(scene: k, t: tl.localTime(at: c), width: w, pans: true)
        }
        guard let k = drawn(selection) else { return nil }
        return r.image(scene: k, t: playHead, width: w, pans: true)
    }

    /// The reel clock in Play; it stops at the end, as the player's does.
    func clock(_ date: Date) -> Double {
        let tl = timeline
        guard playing, let s = playStart else { return playBase }
        let t = tl.advance(from: playBase, by: date.timeIntervalSince(s), speed: 1)
        if t >= tl.total {
            DispatchQueue.main.async { self.playBase = tl.total; self.playStart = nil; self.playing = false }
            return tl.total
        }
        return t
    }

    /// The draft scene playing at the reel clock.
    func sceneAt(_ date: Date) -> Int? {
        guard let r = reel, let d = draft else { return nil }
        let tl = timeline
        guard tl.count > 0 else { return nil }
        let id = r.sceneIDs[tl.index(at: clock(date))]
        return d.scenes.firstIndex { $0.id == id }
    }

    private func modeChanged() {
        if mode == .play { commitText(); goTo = nil }
        if mode == .play { play(fromSelection: true) } else { pause(); playing = false }
        debugLog("maker: mode \(mode.rawValue)")
    }

    /// Play: the list follows the scene playing (no text is pending: the fields are off while it plays).
    func follow(_ i: Int) {
        selection = i
        syncText()
    }

    /// Play from the selected scene (or from where it paused).
    func play(fromSelection: Bool = false) {
        let tl = timeline
        if fromSelection { playBase = drawn(selection).map { tl.start(of: $0) } ?? 0 }
        if playBase >= tl.total { playBase = 0 }
        playStart = Date()
        playing = true
    }

    func pause() {
        playBase = clock(Date())
        playStart = nil
        playing = false
        if let i = sceneAtBase() { selection = i; syncText() }
    }

    private func sceneAtBase() -> Int? {
        guard let r = reel, let d = draft, timeline.count > 0 else { return nil }
        let id = r.sceneIDs[timeline.index(at: playBase)]
        return d.scenes.firstIndex { $0.id == id }
    }

    // MARK: edits (each through the document, so it can be undone)

    /// A scene-level edit: the chosen piece is let go (a removed or moved scene would leave its number on another).
    private func edit(_ name: String, select: Int? = nil, _ change: (inout ReelDraft) -> Bool) {
        commitText()
        editNow(name, select: select, piece: .none, change)
    }

    /// Every edit path calls `commitText()` first (through `edit`, or itself, as addScene and duplicateScene do):
    /// `replace` resets the typed text to the draft's, so an edit that skipped it would drop what was typed.
    private func editNow(_ name: String, select: Int? = nil, piece: PieceChoice = .keep, _ change: (inout ReelDraft) -> Bool) {
        guard var d = draft, change(&d) else { return }
        document?.apply(d, name, select: select, piece: piece)
    }

    func setPlace(_ i: Int, _ p: String) { edit("Change Place") { $0.setPlace(i, p) } }
    func setTime(_ i: Int, _ t: String?) { edit("Change Time of Day") { $0.setTime(i, t) } }
    func newPlace(_ i: Int, frame: String) {
        edit("New Place") { d in d.addPlace(frame: frame).map { d.setPlace(i, $0) } ?? false }
    }
    func addScene() {
        commitText()
        guard var d = draft, let at = d.addScene(after: selection) else { return }
        document?.apply(d, "Add Scene", select: at)
    }
    func duplicateScene() {
        commitText()
        guard var d = draft, let at = d.duplicateScene(selection) else { return }
        document?.apply(d, "Duplicate Scene", select: at)
    }
    func removeScene() { edit("Remove Scene", select: max(0, selection - 1)) { $0.removeScene(selection) } }
    func moveScene(by n: Int) {
        let to = selection + n
        guard let d = draft, d.scenes.indices.contains(to) else { return }
        edit("Move Scene", select: to) { $0.moveScene(from: selection, to: to) }
    }
    func moveScenes(from: IndexSet, to: Int) {
        guard let f = from.first, from.count == 1 else { return }
        let dest = to > f ? to - 1 : to
        edit("Move Scene", select: dest) { $0.moveScene(from: f, to: dest) }
    }

    /// The scene a check line is about, chosen (Edit).
    func selectProblem(_ line: String) {
        if selectProblemPiece(line) || selectProblemActor(line) { return }
        if selectWordProblem(line) { return }
        guard let i = draft?.scene(forProblem: line) else { return }
        mode = .edit
        choose(i)
    }
}

// MARK: the window

struct ReelMakerView: View {
    @ObservedObject var model: ReelMakerModel
    @Environment(\.displayScale) private var displayScale
    enum Field: Hashable { case title, sceneName, pieceID, actorName, stage, sign(Int) }
    @FocusState private var focus: Field?
    @State private var drawWidth: Int? = nil

    var body: some View {
        if let d = model.draft {
            HStack(spacing: 0) {
                VSplitView {
                    sceneList(d)
                        .frame(minHeight: 200)
                    LibraryPanel(model: model)
                        .frame(minHeight: 240)
                }
                .frame(width: 270)
                Divider()
                VStack(spacing: 10) {
                    header(d)
                    if model.protectedNote {
                        Text("This reel is part of a reel pack or of Staged itself. Saving makes a copy where you choose; the original isn't changed.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("maker.protected")
                    }
                    stage(d)
                    if let n = model.stageNote, model.mode == .edit {
                        Label(n, systemImage: "info.circle")
                            .font(.callout)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("maker.stageNote")
                    }
                    if model.mode == .edit { editControls(d) } else { playControls() }
                    Divider()
                    checkList(d)
                }
                .padding(14)
                Divider()
                Group {
                    if model.chosenActor != nil && model.mode == .edit { CastInspector(model: model, focus: $focus) }
                    else if model.bar != nil && model.mode == .edit {
                        // an offstage voice's line: no actor to show, only the line
                        ScrollView { BarInspector(model: model).padding(14) }
                    }
                    else { PieceInspector(model: model, focus: $focus) }
                }
                .frame(width: 300)
                .frame(maxHeight: .infinity, alignment: .top)
            }
            .frame(minWidth: 1200, minHeight: 720)
            .onChange(of: focus) { old, _ in if old != nil { model.commitText() } }   // leaving a field keeps its text
        } else {
            Text("No reel.").frame(minWidth: 1200, minHeight: 720)
        }
    }


    // MARK: header: the reel's title and the mode

    private func header(_ d: ReelDraft) -> some View {
        HStack(spacing: 12) {
            TextField("Reel title", text: $model.titleText)
                .focused($focus, equals: .title)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
                .onSubmit { model.commitText() }
                .accessibilityLabel("Reel title")
                .accessibilityIdentifier("maker.title")
                .disabled(model.mode == .play)
            Picker("Mode", selection: $model.mode) {
                Text("Edit").tag(ReelMakerModel.Mode.edit)
                Text("Play").tag(ReelMakerModel.Mode.play)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 140)
            .accessibilityLabel("Mode")
            .accessibilityIdentifier("maker.mode")
        }
    }

    // MARK: the scene list

    private func sceneList(_ d: ReelDraft) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Scenes")
                .font(.headline)
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 6)
            List(selection: Binding(get: { model.selection }, set: { if let s = $0 { model.choose(s) } })) {
                ForEach(Array(d.scenes.enumerated()), id: \.offset) { i, s in
                    sceneRow(d, i, s).tag(i)
                }
                .onMove { from, to in model.moveScenes(from: from, to: to) }
            }
            .listStyle(.sidebar)
            .disabled(model.mode == .play)
            .accessibilityIdentifier("maker.scenes")
            HStack(spacing: 6) {
                Button { model.addScene() } label: { Image(systemName: "plus") }
                    .help("Add a scene after this one, on the same set")
                    .accessibilityLabel("Add scene")
                    .accessibilityIdentifier("maker.add")
                Button { model.duplicateScene() } label: { Image(systemName: "plus.square.on.square") }
                    .help("Duplicate this scene")
                    .accessibilityLabel("Duplicate scene")
                    .accessibilityIdentifier("maker.duplicate")
                Button { model.removeScene() } label: { Image(systemName: "minus") }
                    .help("Remove this scene")
                    .disabled(d.scenes.count < 2)
                    .accessibilityLabel("Remove scene")
                    .accessibilityIdentifier("maker.remove")
                Spacer()
                Button { model.moveScene(by: -1) } label: { Image(systemName: "chevron.up") }
                    .help("Move this scene earlier")
                    .disabled(model.selection == 0)
                    .accessibilityLabel("Move scene up")
                    .accessibilityIdentifier("maker.up")
                Button { model.moveScene(by: 1) } label: { Image(systemName: "chevron.down") }
                    .help("Move this scene later")
                    .disabled(model.selection >= d.scenes.count - 1)
                    .accessibilityLabel("Move scene down")
                    .accessibilityIdentifier("maker.down")
            }
            .buttonStyle(.borderless)
            .padding(10)
            .disabled(model.mode == .play)
        }
    }

    private func sceneRow(_ d: ReelDraft, _ i: Int, _ s: ReelDraft.Scene) -> some View {
        let length = model.sceneLength(i)
        let name = s.title.isEmpty ? "Scene \(i + 1)" : s.title
        let place = [s.place.isEmpty ? "no place" : s.place, s.frame, s.time].compactMap { $0 }.joined(separator: " · ")
        return VStack(alignment: .leading, spacing: 2) {
            Text("\(i + 1). \(name)").lineLimit(2)
            Text(model.drawn(i) == nil && model.reel != nil && !model.checking ? "\(place) · not drawn" : "\(place) · \(length > 0 ? String(format: "%.0f s", length) : "…")")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("maker.scene.\(i + 1)")
        .contextMenu {
            Button("Add Scene") { model.choose(i); model.addScene() }
            Button("Duplicate Scene") { model.choose(i); model.duplicateScene() }
            Button("Remove Scene") { model.choose(i); model.removeScene() }.disabled(d.scenes.count < 2)
        }
    }

    // MARK: the stage

    private func stage(_ d: ReelDraft) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 12, paused: !(model.mode == .play && model.playing))) { tl in
            let img = model.frame(at: tl.date, width: drawWidth)
            GeometryReader { geo in
                let box = PictureFit.box(space: geo.size, image: img.map { CGSize(width: $0.width, height: $0.height) })
                let want = PictureFit.renderWidth(boxWidth: box.width, scale: displayScale, cap: PictureFit.playerCap)
                stagePicture(img, box: box, d)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onAppear { drawWidth = want.map { ($0 + 63) / 64 * 64 } }
                .onChange(of: want) { _, w in
                    let r = w.map { ($0 + 63) / 64 * 64 }      // a few pixels either way is the same box
                    if r != drawWidth { drawWidth = r }
                }
                .onChange(of: model.mode == .play ? model.sceneAt(tl.date) : nil) { _, i in
                    if let i, model.playing { model.follow(i) }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Stage")
            .accessibilityValue(stageValue)
            .accessibilityIdentifier("maker.stage")
        }
        .frame(minHeight: 300)
        .focusable(model.mode == .edit)
        .focused($focus, equals: .stage)
        .focusEffectDisabled()
        .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { k in
            guard model.mode == .edit, model.piece != nil || model.actor != nil else { return .ignored }
            let step: Double = k.modifiers.contains(.shift) ? 50 : 5
            switch k.key {
            case .leftArrow: model.nudge(dx: -step, dy: 0)
            case .rightArrow: model.nudge(dx: step, dy: 0)
            case .upArrow: model.nudge(dx: 0, dy: -step)
            default: model.nudge(dx: 0, dy: step)
            }
            return .handled
        }
        .onDeleteCommand { model.deleteChosen() }
        .onExitCommand {
            model.commitText()
            if model.goTo != nil { model.goTo = nil } else { model.piece = nil; model.actor = nil }
            model.syncPieceText()
        }
        .simultaneousGesture(TapGesture().onEnded { focus = .stage })
    }

    @ViewBuilder private func stagePicture(_ img: CGImage?, box: CGSize, _ d: ReelDraft) -> some View {
        ZStack {
            if let img {
                Image(decorative: img, scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: box.width, height: box.height)
                    .border(Color.black, width: 2)
                if model.mode == .edit {
                    StageOverlay(model: model, size: box, pressed: { focus = .stage })
                }
            } else {
                Text(stageMessage(d))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 480)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .dropDestination(for: String.self) { items, _ in
                        guard model.mode == .edit, let s = items.first, let dr = MakerLibrary.shared.drawing(dragged: s) else { return false }
                        model.drop(dr, at: nil)
                        return true
                    }
            }
        }
    }

    private var stageValue: String {
        if let a = model.chosenActor { return "\(a.name) chosen" + (model.goTo != nil ? ", Go to is on" : "") }
        guard let p = model.chosenPiece else { return "Nothing chosen" }
        return "\(p.id ?? p.use ?? "A piece") chosen"
    }

    private func stageMessage(_ d: ReelDraft) -> String {
        if model.checking { return "Drawing…" }
        if model.reel == nil { return "The reel can't be drawn yet. The check below says why." }
        let id = d.scenes.indices.contains(model.selection) ? d.scenes[model.selection].id : ""
        let why = model.problems.first { d.scene(forProblem: $0) == model.selection } ?? "it has nothing in it that can be drawn"
        return "This scene isn't drawn\(id.isEmpty ? "" : " (\(id))"): \(why)."
    }

    // MARK: Edit: the play head and the scene's fields

    private func editControls(_ d: ReelDraft) -> some View {
        let i = model.selection
        let s = d.scenes.indices.contains(i) ? d.scenes[i] : nil
        let length = model.sceneLength(i)
        return VStack(spacing: 8) {
            TimelinePanel(model: model, length: length)
            if let s {
                HStack(spacing: 12) {
                    TextField("Scene name", text: $model.sceneNameText)
                        .focused($focus, equals: .sceneName)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { model.commitText() }
                        .frame(minWidth: 200)
                        .accessibilityLabel("Scene name")
                        .accessibilityIdentifier("maker.sceneName")
                }
                HStack(spacing: 12) {
                    Picker("Place", selection: Binding(get: { s.place }, set: { model.setPlace(i, $0) })) {
                        if !d.places.contains(where: { $0.name == s.place }) { Text(s.place.isEmpty ? "None" : s.place).tag(s.place) }
                        ForEach(d.places, id: \.name) { p in Text("\(p.name) (\(p.frame), \(p.time))").tag(p.name) }
                    }
                    .frame(minWidth: 180, maxWidth: 280)
                    .accessibilityIdentifier("maker.place")
                    Menu("New Place") {
                        ForEach(HouseReel.frames, id: \.self) { f in
                            Button(Self.frameName(f)) { model.newPlace(i, frame: f) }
                        }
                    }
                    .fixedSize()
                    .help("Add a place with one of the format's frames, by day, and use it for this scene")
                    .accessibilityIdentifier("maker.newPlace")
                    Picker("Time", selection: Binding(get: { s.ownTime ?? "" }, set: { model.setTime(i, $0.isEmpty ? nil : $0) })) {
                        Text("The place's (\(s.placeTime ?? "day"))").tag("")
                        ForEach(HouseReel.times, id: \.self) { t in Text(t).tag(t) }
                    }
                    .frame(minWidth: 160, maxWidth: 220)
                    .accessibilityIdentifier("maker.time")
                }
            }
        }
    }

    static func frameName(_ f: String) -> String {
        switch f {
        case "street": return "Street"
        case "room": return "Room"
        default: return "Open Country"
        }
    }

    // MARK: Play

    private func playControls() -> some View {
        HStack(spacing: 12) {
            Button { model.playing ? model.pause() : model.play() } label: { Text(model.playing ? "Pause" : "Play").frame(width: 60) }
                .keyboardShortcut(.space, modifiers: [])
                .accessibilityIdentifier("maker.play")
            Button("From This Scene") { model.play(fromSelection: true) }
                .accessibilityIdentifier("maker.playFromScene")
            Spacer()
            Text("Playing the reel as the player plays it. Switch to Edit to change it.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: the check

    private func checkList(_ d: ReelDraft) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Check").font(.headline)
                if model.checking { ProgressView().controlSize(.small) }
                Text(checkSummary)
                    .font(.callout)
                    .foregroundStyle(model.problems.isEmpty ? Color.secondary : Color.primary)
                    .accessibilityIdentifier("maker.checkSummary")
            }
            List {
                ForEach(model.problems.indices.map { "p\($0)" }, id: \.self) { key in
                    let line = model.problems[Int(key.dropFirst())!]
                    Button { model.selectProblem(line) } label: {
                        Label(line, systemImage: "exclamationmark.triangle")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(d.scene(forProblem: line) == nil ? "A problem with the reel as a whole" : "Show the scene")
                    .accessibilityIdentifier("maker.problem")
                }
                ForEach(model.fallbacks.indices.map { "f\($0)" }, id: \.self) { key in
                    let line = model.fallbacks[Int(key.dropFirst())!]
                    Label(line, systemImage: "arrow.triangle.swap").foregroundStyle(.secondary)
                }
                ForEach(model.notes.indices.map { "n\($0)" }, id: \.self) { key in
                    let line = model.notes[Int(key.dropFirst())!]
                    Button { model.selectProblem(line) } label: {
                        Label(line, systemImage: "info.circle").foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .listStyle(.inset)
            .frame(height: 130)
            .accessibilityIdentifier("maker.check")
        }
    }

    private var checkSummary: String { model.checkSummary }
}

// MARK: menus

/// File ▸ Save (⌘S), Save As… (⇧⌘S) and Revert to Saved, for the reel maker window in front (the document of the
/// main window). File ▸ New Reel and Open in Reel Maker… are at the top of the File menu (`ReelCommands`).
struct ReelMakerCommands: Commands {
    var body: some Commands {
        CommandGroup(replacing: .saveItem) {
            Button("Close") { (NSApp.keyWindow ?? NSApp.mainWindow)?.performClose(nil) }
                .keyboardShortcut("w", modifiers: .command)
            Button("Save") { ReelMakerCommands.current { $0.save(nil) } }
                .keyboardShortcut("s", modifiers: .command)
            Button("Save As…") { ReelMakerCommands.current { $0.saveAs(nil) } }
                .keyboardShortcut("s", modifiers: [.command, .shift])
            Button("Revert to Saved") { ReelMakerCommands.current { $0.revertToSaved(nil) } }
        }
    }

    /// The reel maker document of the main window; a beep when the window in front is the shelf or the player.
    static func current(_ act: (NSDocument) -> Void) {
        if let d = NSDocumentController.shared.currentDocument { act(d) } else { NSSound.beep() }
    }

    /// File ▸ New Reel (⌘N) and Open in Reel Maker… (⌥⌘O).
    static func newReel() { NSDocumentController.shared.newDocument(nil) }
    static func openInMaker() { NSDocumentController.shared.openDocument(nil) }
    /// File ▸ Edit in Reel Maker: the player's reel file, in the reel maker.
    static func edit(_ url: URL) {
        (NSDocumentController.shared as? ReelDocumentController)?.openInMaker(url) { _, error in
            if let error { NSApp.presentError(error) }
        }
    }
}

#if DEBUG
extension ReelMakerDocument {
    /// Debug only, for the screenshots and the scripted check: `--maker-new` makes a new reel; `--maker-open <reel>`
    /// opens one in the reel maker; then `--maker-select <n>` chooses scene n (from 1), `--maker-at <s>` sets the play
    /// head, `--maker-mode play` plays, and `--maker-edit-time <time>` changes the chosen scene's time (an edit, so the
    /// check reruns and the window shows the edited dot). RM2: `--maker-new-place <frame>` puts the chosen scene in a
    /// new place; `--maker-add <drawing> <u> <v>` (any number of times) drops a library drawing at that point of the
    /// picture (fractions, 0 to 1; `-` for both is Add to Stage), through the same call a drop makes, one after
    /// another as each check finishes; `--maker-pick <u> <v>` then clicks the stage there; `--maker-save-as <path>`
    /// saves the reel there; `--maker-set-look <variant>` sets the picked piece's look; `--maker-remove <n>` first deletes the chosen scene's piece n (from 1).
    /// RM3: `--maker-goto <u> <v>` is a Go to click for the chosen actor there (Go to turns on), `--maker-goto-on`
    /// turns Go to on, `--maker-sit-here` adds Sit Down Here, `--maker-then-at <s>` moves the play head; all of these,
    /// the adds and the picks run in the order given. RM4: `--maker-bar-move <actor> <n> <start>` drags that actor's
    /// bar n (from 1) to start at <start> seconds, `--maker-bar-resize <actor> <n> <seconds>` drags its end,
    /// `--maker-bar-choose <actor> <n>` chooses it, `--maker-zoom <points a second>` zooms the timeline, and `--maker-bar-add <actor> <verb> <at> <words or ->` adds one
    /// at that time from the add menu (`-`: one that needs a click, which Go to then waits for), in the same order.
    /// RM5a: `--maker-inspector <scene|reel>` shows that tab; `--maker-card <title> <seconds or ->` and
    /// `--maker-card-line <text>` make or change the chosen scene's card, `--maker-opening <title> <seconds or ->` and
    /// `--maker-opening-line <text>` the opening card, `--maker-credit <text>` and `--maker-rights <text>` the reel's;
    /// `--maker-caption <at> <text>` adds a caption at that scene time, `--maker-caption-sound <n>` (from 1) turns its
    /// sound on; `--maker-action-caption <actor> <n> <text>` and `--maker-action-horns <actor> <n>` write that bar's
    /// own caption and horns, `--maker-horns <actor> <from> <to>` adds a horns mark; `--maker-camera <x> <y> <w>` writes
    /// the scene's camera, `--maker-pan <at> <seconds> <x> <y> <w>` adds a camera move (at is scene time);
    /// `--maker-item-choose <captions|marks|camera|cards> <n>`, `--maker-item-move <row> <n> <start>` (the play head's
    /// clock) and `--maker-item-resize <row> <n> <length>` choose and drag that row's item n (from 1). All run in the
    /// order given, with the others. RM5b: `--maker-coast-riders <actor> <n> <name,name or ->` and
    /// `--maker-coast-ends <actor> <n> <rest|cut>` change who rides and how it ends on that actor's bar n (a coast); a
    /// coast is added with `--maker-bar-add <sled> coast <at> -` then `--maker-goto <u> <v>` on the slope piece.
    private static var argumentsApplied = false
    static func applyLaunchArguments() {
        // SwiftUI may make the App more than once; the arguments make one document
        guard !argumentsApplied else { return }
        argumentsApplied = true
        let a = CommandLine.arguments
        func value(_ k: String) -> String? { a.firstIndex(of: k).flatMap { a.count > $0 + 1 ? a[$0 + 1] : nil } }
        let open = value("--maker-open")
        guard a.contains("--maker-new") || open != nil else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            func then(_ doc: NSDocument?) {
                guard let doc = doc as? ReelMakerDocument else { debugLog("maker: no document"); return }
                let m = doc.model
                if let s = value("--maker-select"), let n = Int(s) { m.choose(n - 1) }
                if let s = value("--maker-at"), let t = Double(s) { m.playHead = t }
                if let s = value("--maker-zoom"), let z = Double(s) { m.timelineZoom = z }
                if let t = value("--maker-edit-time") { m.setTime(m.selection, t) }
                if let f = value("--maker-new-place") { m.newPlace(m.selection, frame: f) }
                if let r = value("--maker-remove"), let n = Int(r) { m.piece = n - 1; m.deleteChosen() }
                // the stage's steps, in the order given (RM2's adds and pick; RM3's Go to clicks and more)
                enum Op { case add(String, String, String), pick(Double, Double), goTo(Double, Double), goToOn, sitHere, at(Double),
                         barMove(String, Int, Double), barResize(String, Int, Double), barChoose(String, Int), barAdd(String, String, Double, String),
                         word(String, [String]), rename(Int, String) }
                var ops: [Op] = []
                for (i, x) in a.enumerated() {
                    switch x {
                    case "--maker-add" where a.count > i + 3: ops.append(.add(a[i + 1], a[i + 2], a[i + 3]))
                    case "--maker-pick" where a.count > i + 2: if let u = Double(a[i + 1]), let v = Double(a[i + 2]) { ops.append(.pick(u, v)) }
                    case "--maker-goto" where a.count > i + 2: if let u = Double(a[i + 1]), let v = Double(a[i + 2]) { ops.append(.goTo(u, v)) }
                    case "--maker-goto-on": ops.append(.goToOn)
                    case "--maker-sit-here": ops.append(.sitHere)
                    case "--maker-then-at" where a.count > i + 1: if let t = Double(a[i + 1]) { ops.append(.at(t)) }
                    case "--maker-bar-move" where a.count > i + 3:
                        if let n = Int(a[i + 2]), let t = Double(a[i + 3]) { ops.append(.barMove(a[i + 1], n, t)) }
                    case "--maker-bar-resize" where a.count > i + 3:
                        if let n = Int(a[i + 2]), let t = Double(a[i + 3]) { ops.append(.barResize(a[i + 1], n, t)) }
                    // RM7: a piece's Name field, typed and committed (the inspector's own path)
                    case "--maker-rename-piece" where a.count > i + 2: if let k = Int(a[i + 1]) { ops.append(.rename(k - 1, a[i + 2])) }
                    case "--maker-bar-choose" where a.count > i + 2: if let n = Int(a[i + 2]) { ops.append(.barChoose(a[i + 1], n)) }
                    case "--maker-bar-add" where a.count > i + 4:
                        if let t = Double(a[i + 3]) { ops.append(.barAdd(a[i + 1], a[i + 2], t, a[i + 4])) }
                    default:
                        if let n = ReelMakerModel.wordArgumentArity[x], a.count > i + n { ops.append(.word(x, Array(a[(i + 1)...(i + n)]))) }
                    }
                }
                let saveAs = value("--maker-save-as")
                MakerLibrary.shared.load()
                func step(_ rest: ArraySlice<Op>) {
                    // each after the library is read and the last check has finished, so a drop lands on the drawn stage
                    guard MakerLibrary.shared.loaded, !m.checking else {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { step(rest) }; return
                    }
                    if let op = rest.first {
                        switch op {
                        case .add(let id, let u, let v):
                            if let dr = MakerLibrary.shared.drawing(id: id) {
                                if let x = Double(u), let y = Double(v) { m.drop(dr, at: CGPoint(x: x, y: y)) } else { m.addToStage(dr) }
                            } else { debugLog("maker: no drawing \(id) in the library") }
                        case .pick(let u, let v):
                            m.goTo = nil
                            m.pick(at: CGPoint(x: u, y: v)); m.syncPieceText()
                            debugLog("maker: picked \(m.actor ?? m.piece.map(String.init) ?? "nothing")")
                        case .goToOn: m.goTo = GoTo()
                        case .goTo(let u, let v):
                            if m.goTo == nil { m.goTo = GoTo() }
                            m.pick(at: CGPoint(x: u, y: v))
                            debugLog("maker: go to \(u) \(v): \(m.chosenActions.last.map(m.describe) ?? "nothing")")
                        case .sitHere: m.sitHere()
                        case .at(let t): m.playHead = t
                        case .barMove(let who, let n, let t):
                            if let (row, b) = m.barRef(who, n) { m.moveBar(row, b, to: t) } else { debugLog("maker: no bar \(who) \(n)") }
                            debugLog("maker: bar move \(who) \(n) to \(t): \(m.stageNote ?? "done")")
                        case .barResize(let who, let n, let t):
                            if let (row, b) = m.barRef(who, n) { m.resizeBar(row, b, to: t) } else { debugLog("maker: no bar \(who) \(n)") }
                            debugLog("maker: bar resize \(who) \(n) to \(t): \(m.stageNote ?? "done")")
                        case .barChoose(let who, let n): if let (row, b) = m.barRef(who, n) { m.chooseBar(row, b) }
                        case .word(let flag, let args): m.runWordArgument(flag, args)
                        case .rename(let k, let name):
                            m.actor = nil; m.piece = k; m.syncPieceText()
                            m.pieceIDText = name; m.commitText()
                            debugLog("maker: renamed piece \(k + 1) to \(name): \(m.draft?.piece(m.selection, k)?.id ?? "nothing")")
                        case .barAdd(let who, let verb, let t, let text):
                            if let row = m.sceneTimeline.row(who) {
                                m.playHead = t
                                if text == "-" { m.startTimedGoTo(row, verb) }
                                else { m.addTimed(row, verb, verb == "say" || verb == "think" ? [("text", .string(text))] : []) }
                            }
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { step(rest.dropFirst()) }
                        return
                    }
                    if let v = value("--maker-set-look") { m.setChosen("variant", .string(v), "Change Look") }
                    if let saveAs {
                        doc.save(to: URL(fileURLWithPath: saveAs), ofType: reelType.identifier, for: .saveAsOperation) { e in
                            debugLog(e.map { "maker: save failed: \($0.localizedDescription)" } ?? "maker: saved as \(saveAs)")
                        }
                    }
                    if value("--maker-mode") == "play" { DispatchQueue.main.asyncAfter(deadline: .now() + 2) { m.mode = .play } }
                    // RM7: `--maker-menu-shot <row> <png>`, a row's + menu items drawn from the menu's own view (the open menu is
                    // a system menu, which a window picture can't hold)
                    if let i = a.firstIndex(of: "--maker-menu-shot"), a.count > i + 2 {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                            guard let row = m.sceneTimeline.row(a[i + 1]) else { debugLog("maker: no row \(a[i + 1])"); return }
                            let host = NSHostingView(rootView: VStack(alignment: .leading, spacing: 8) { TimelineAddMenu(model: m, row: row) }
                                .padding(16).frame(width: 340, alignment: .leading).background(Color(nsColor: .windowBackgroundColor)))
                            let size = host.fittingSize
                            let w = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
                            w.contentView = host; host.layoutSubtreeIfNeeded()
                            guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
                            host.cacheDisplay(in: host.bounds, to: rep)
                            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: a[i + 2]))
                            debugLog("maker: menu shot \(row.name) (\(row.kind.rawValue)) \(rep.pixelsWide)x\(rep.pixelsHigh)")
                        }
                    }
                    // RM7: `--maker-shot <png>`, the maker's window as it draws itself, once the check has caught up
                    if let shot = value("--maker-shot") {
                        func take(_ n: Int) {
                            guard !m.checking || n > 50 else { DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { take(n + 1) }; return }
                            guard let view = doc.windowControllers.first?.window?.contentView,
                                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { debugLog("maker: no window to shoot"); return }
                            view.cacheDisplay(in: view.bounds, to: rep)
                            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: shot))
                            debugLog("maker: window shot \(rep.pixelsWide)x\(rep.pixelsHigh)")
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { take(0) }
                    }
                }
                if !ops.isEmpty || value("--maker-shot") != nil || a.contains("--maker-menu-shot") || saveAs != nil { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { step(ops[...]) } }
                else if value("--maker-mode") == "play" { DispatchQueue.main.asyncAfter(deadline: .now() + 2) { m.mode = .play } }
            }
            if let open {
                (NSDocumentController.shared as? ReelDocumentController)?.openInMaker(URL(fileURLWithPath: open)) { doc, error in
                    if let error { debugLog("maker: open failed: \(error.localizedDescription)") }
                    then(doc)
                }
            } else {
                then(try? NSDocumentController.shared.openUntitledDocumentAndDisplay(true))
            }
        }
    }
}
#endif

extension ReelMakerModel {
    /// The check's one line beside "Check" (`maker.checkSummary`); the release checks' driver reads it too (AC5).
    var checkSummary: String {
        let p = problems.count, f = fallbacks.count, n = notes.count
        if p == 0 && f == 0 && n == 0 { return checking ? "Checking…" : "No problems." }
        var parts: [String] = []
        if p > 0 { parts.append("\(p) problem\(p == 1 ? "" : "s")") }
        if f > 0 { parts.append("\(f) word\(f == 1 ? "" : "s") replaced") }
        if n > 0 { parts.append("\(n) note\(n == 1 ? "" : "s")") }
        return parts.joined(separator: ", ") + (p > 0 ? ". The reel still saves; the player leaves out what a problem names." : ".")
    }
}
