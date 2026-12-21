import SwiftUI
import AppKit
import CryptoKit
import ImageIO
import UniformTypeIdentifiers
import StageCore

// The library (G1, D-0045): the app's window opens on a shelf of reels, like a books app. A sidebar of collections
// (All Reels, Added, Comes with Staged), a grid of covers with each reel's title and lengths, and a search by title.
// Choosing a cover plays the reel's first length in the player, which is unchanged; the window's Library button and
// View ▸ Show Library come back here. File ▸ Add Reel…, a drop on the window and a double-click in Finder install a
// `.stagedreel` through the pack store (P2, FORMAT-2 13.4). Remove from Library… is offered only for an added reel.
// Meaning is never colour alone: "Not from Big Shame Software" is a symbol and words; the focused cover has a thick
// outline. The shelf reads the store without constructing PackStore; only adding and removing do.

/// The reel pack type (project.yml; FORMAT-2 13.1).
let reelPackType = UTType(exportedAs: "io.github.big-shame-software.staged.reel-pack", conformingTo: .package)

/// Whether a file is a reel pack: its type, or its extension when the type isn't known yet (a copy not seen by Finder).
func isReelPack(_ url: URL) -> Bool {
    if url.pathExtension.lowercased() == "stagedreel" { return true }
    return (try? url.resourceValues(forKeys: [.contentTypeKey]).contentType?.conforms(to: reelPackType)) ?? false
}

/// One library for the window and the menus.
let library = Library()

final class Library: ObservableObject {
    enum Collection: String, CaseIterable, Identifiable {
        case all, added, bundled
        var id: String { rawValue }
        var title: String {
            switch self {
            case .all: return "All Reels"
            case .added: return "Added"
            case .bundled: return "Comes with Staged"
            }
        }
        var symbol: String {
            switch self {
            case .all: return "books.vertical"
            case .added: return "plus.square.on.square"
            case .bundled: return "shippingbox"
            }
        }
    }

    /// A message shown in an alert: a title and the plain words under it.
    struct Note: Identifiable {
        let id = UUID()
        let title: String
        let body: String
    }

    @Published private(set) var items: [ShelfItem] = []
    @Published private(set) var loaded = false
    @Published var collection: Collection = .all
    @Published var query = ""
    @Published var focusedID: String? = nil
    @Published private(set) var busy: String? = nil              // "Adding Plan 9…" while an install runs
    @Published var note: Note? = nil
    private var asking = false                                   // the remove confirmation is up

    /// The pack store's folder. In Debug builds `--library-root <folder>` points at another store (a test one).
    static var storeRoot: URL? {
        #if DEBUG
        let a = CommandLine.arguments
        if let i = a.firstIndex(of: "--library-root"), a.count > i + 1 { return URL(fileURLWithPath: a[i + 1], isDirectory: true) }
        #endif
        return PackStore.applicationSupportRoot()
    }

    /// The reels the app bundles today: its own reels (Resources) and the house productions (D-0037).
    static var bundledReels: [URL] {
        (Bundle.main.urls(forResourcesWithExtension: "reel", subdirectory: nil) ?? [])
            + (Bundle.main.urls(forResourcesWithExtension: "reel", subdirectory: "productions") ?? [])
    }

    func count(_ c: Collection) -> Int { items.filter { Self.matches($0, c) }.count }

    static func matches(_ item: ShelfItem, _ c: Collection) -> Bool {
        switch c {
        case .all: return true
        case .added: return item.kind == .added
        case .bundled: return item.kind == .bundled
        }
    }

    var searching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    /// The covers the grid shows: the chosen collection, filtered by the search.
    var shown: [ShelfItem] {
        let q = query.trimmingCharacters(in: .whitespaces)
        return items.filter { Self.matches($0, collection) }
            .filter { q.isEmpty || $0.title.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }

    private var loads = 0

    /// Reads the shelf again (off the main thread: pack.json and reel titles are small file reads). Only the newest
    /// read is kept, so a slow earlier one can't overwrite it.
    func load(then: (() -> Void)? = nil) {
        let root = Self.storeRoot, reels = Self.bundledReels
        loads += 1
        let mine = loads
        DispatchQueue.global(qos: .userInitiated).async {
            let list = ReelShelf.load(bundledReels: reels, storeRoot: root)
            DispatchQueue.main.async {
                guard mine == self.loads else { return }
                self.items = list
                self.loaded = true
                if let f = self.focusedID, !list.contains(where: { $0.id == f }) { self.focusedID = nil }
                player.setAdded(list.filter { $0.kind == .added })
                then?()
            }
        }
    }

    /// Plays a reel: its first length, in the player, from the start.
    func play(_ item: ShelfItem) {
        focusedID = item.id
        if player.play(item) { player.onShelf = false }
    }

    // MARK: adding

    /// File ▸ Add Reel…
    func showAddPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [reelPackType]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = "Choose a reel file (.stagedreel) to add to your library."
        panel.prompt = "Add"
        if panel.runModal() == .OK, let url = panel.url { add(url) }
    }

    /// Installs a reel pack through the store. A refused pack installs nothing and says why, in a note.
    func add(_ url: URL) {
        player.onShelf = true
        guard busy == nil else {
            note = Note(title: "Staged is still adding a reel", body: "Add \(url.lastPathComponent) again when it has finished.")
            return
        }
        guard let root = Self.storeRoot else {
            note = Note(title: "Staged can't find its library folder", body: "Nothing was added.")
            return
        }
        let name = url.deletingPathExtension().lastPathComponent
        busy = "Adding \(name)…"
        debugLog("library: add \(url.lastPathComponent)")
        DispatchQueue.global(qos: .userInitiated).async {
            let result: Result<PackStore.InstallResult, Error> = Result { try PackStore(root: root).install(url) }
            DispatchQueue.main.async {
                self.busy = nil
                switch result {
                case .success(.installed(let e)):
                    debugLog("library: installed \(e.id) version \(e.version)")
                    self.load { self.show("pack:\(e.id)") }
                case .success(.updated(let e, let from)):
                    debugLog("library: updated \(e.id) from \(from) to \(e.version)")
                    self.note = Note(title: "Updated “\(e.title)”",
                                     body: "Version \(e.version) replaces version \(from) in your library.")
                    self.load { self.show("pack:\(e.id)") }
                case .success(.alreadyInstalled(let e)):
                    debugLog("library: already installed \(e.id) version \(e.version)")
                    self.note = Note(title: "“\(e.title)” is already installed",
                                     body: "Your library has version \(e.version). A reel file replaces it only when its version is higher.")
                    self.show("pack:\(e.id)")
                case .failure(let error):
                    let problems = (error as? PackStore.Refused)?.problems ?? [error.localizedDescription]
                    debugLog("library: refused \(url.lastPathComponent): \(problems.joined(separator: "; "))")
                    self.note = Note(title: "Staged didn't add “\(name)”", body: Self.refusal(problems))
                }
            }
        }
    }

    /// A refused pack in plain words: nothing was added, then each reason on its own line.
    static func refusal(_ problems: [String]) -> String {
        let shown = problems.prefix(8).map { "• " + Self.plain($0) }
        let more = problems.count > 8 ? ["• and \(problems.count - 8) more"] : []
        return (["Nothing was added. This reel file has \(problems.count == 1 ? "a problem" : "problems"):"] + shown + more)
            .joined(separator: "\n")
    }

    /// The store's reasons start lower-case and name files inside the pack; they read as sentences here.
    static func plain(_ s: String) -> String {
        guard let f = s.first else { return s }
        return f.uppercased() + s.dropFirst() + (s.hasSuffix(".") ? "" : ".")
    }

    /// Shows an item: the Added collection if it is added, focused, search cleared.
    private func show(_ id: String) {
        guard let item = items.first(where: { $0.id == id }) else { return }
        query = ""
        if !Self.matches(item, collection) { collection = item.kind == .added ? .added : .bundled }
        focusedID = id
    }

    // MARK: removing

    /// Remove from Library…: asks first, in a sheet where only pressing Remove removes. Never offered for a bundled reel.
    func askToRemove(_ item: ShelfItem) {
        guard item.removable, !asking else { return }
        guard busy == nil else {
            note = Note(title: "Staged is still adding a reel", body: "Remove “\(item.title)” when it has finished.")
            return
        }
        let alert = NSAlert()
        alert.messageText = "Remove “\(item.title)” from your library?"
        alert.informativeText = "Its reels and drawings are deleted from Staged. Stock drawings that another reel uses stay. To have it back, add its reel file again."
        alert.alertStyle = .warning
        // Cancel takes Escape; Remove has no key at all, so only a click (or VoiceOver's press) removes.
        let cancel = alert.addButton(withTitle: "Cancel")
        cancel.keyEquivalent = "\u{1b}"
        let remove = alert.addButton(withTitle: "Remove")
        remove.hasDestructiveAction = true
        remove.keyEquivalent = ""
        remove.setAccessibilityIdentifier("library.remove.confirm")
        asking = true
        let done: (NSApplication.ModalResponse) -> Void = { [weak self] r in
            self?.asking = false
            debugLog("library: remove asked for \(item.id); \(r == .alertSecondButtonReturn ? "Remove" : "Cancel")")
            if r == .alertSecondButtonReturn { self?.remove(item) }
        }
        if let w = player.window { alert.beginSheetModal(for: w, completionHandler: done) } else { done(alert.runModal()) }
    }

    func remove(_ item: ShelfItem) {
        guard item.removable, busy == nil, let id = item.packID, let root = Self.storeRoot else { return }
        debugLog("library: remove \(id)")
        busy = "Removing \(item.title)…"
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { try PackStore(root: root).remove(id) }
            DispatchQueue.main.async {
                self.busy = nil
                switch result {
                case .success(let r):
                    debugLog("library: removed \(id); stock kept \(r.kept.count), dropped \(r.dropped.count)")
                case .failure(let error):
                    let problems = (error as? PackStore.Refused)?.problems ?? [error.localizedDescription]
                    self.note = Note(title: "Staged didn't remove “\(item.title)”", body: problems.map(Self.plain).joined(separator: "\n"))
                }
                self.load()
            }
        }
    }
}

// MARK: the window

/// The window's content: the shelf, or the player with a way back. One window, as before (D-0011's keys need it).
struct RootView: View {
    @ObservedObject var player: Player
    @ObservedObject var library: Library

    var body: some View {
        Group {
            if player.onShelf {
                LibraryView(library: library)
            } else {
                PlayerView(player: player)
                    .toolbar {
                        ToolbarItem(placement: .navigation) {
                            Button { player.onShelf = true } label: { Label("Library", systemImage: "chevron.left") }
                                .labelStyle(.titleAndIcon)
                                .help("Back to your library")
                                .accessibilityIdentifier("player.library")
                        }
                    }
            }
        }
        .background(WindowFrameKeeper())
        .alert("Staged", isPresented: Binding(get: { player.message != nil }, set: { if !$0 { player.message = nil } })) {
            Button("OK") { player.message = nil }
        } message: {
            Text(player.message ?? "")
        }
    }
}

struct LibraryView: View {
    @ObservedObject var library: Library

    var body: some View {
        NavigationSplitView {
            List(selection: Binding(get: { library.collection }, set: { if let c = $0 { library.collection = c } })) {
                Section("Library") {
                    ForEach(Library.Collection.allCases) { c in
                        Label(c.title, systemImage: c.symbol)
                            .badge(library.count(c))
                            .tag(c)
                            .accessibilityLabel("\(c.title), \(library.count(c)) \(library.count(c) == 1 ? "reel" : "reels")")
                            .accessibilityIdentifier("library.collection.\(c.rawValue)")
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 180, ideal: 220, max: 300)
        } detail: {
            content
        }
        .searchable(text: $library.query, placement: .toolbar, prompt: "Search by title")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if let busy = library.busy {
                    HStack(spacing: 6) { ProgressView().controlSize(.small); Text(busy) }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("library.busy")
                } else {
                    Button { library.showAddPanel() } label: { Label("Add Reel…", systemImage: "plus") }
                        .labelStyle(.titleAndIcon)
                        .help("Add a reel file (.stagedreel) to your library")
                        .accessibilityIdentifier("library.add")
                }
            }
        }
        .navigationTitle(library.collection.title)
        .onAppear { library.load(then: firstLoad) }
        .frame(minWidth: 860, minHeight: 560)
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in handleDrop(providers, player, "drop on library") }
        .alert(item: $library.note) { n in
            Alert(title: Text(n.title), message: Text(n.body), dismissButton: .default(Text("OK")))
        }
    }

    /// Read again each time the shelf is shown; the Debug launch arguments apply after the first read.
    private func firstLoad() {
        #if DEBUG
        if !LibraryView.argumentsApplied { LibraryView.argumentsApplied = true; library.applyLaunchArguments() }
        #endif
    }
    static var argumentsApplied = false

    @ViewBuilder private var content: some View {
        if !library.loaded {
            ProgressView("Reading your library…")
        } else if library.collection == .added && library.count(.added) == 0 && !library.searching {
            ContentUnavailableView {
                Label("No added reels yet", systemImage: "film.stack")
            } description: {
                Text("Reels you add appear here. Choose File ▸ Add Reel…, or drop a reel file (.stagedreel) on this window.")
            } actions: {
                Button("Add Reel…") { library.showAddPanel() }
                    .accessibilityIdentifier("library.empty.add")
            }
            .accessibilityIdentifier("library.emptyAdded")
        } else if library.shown.isEmpty {
            ContentUnavailableView.search(text: library.query)
        } else {
            ShelfGrid(library: library, items: library.shown)
        }
    }
}

/// The covers. Clicking one plays it. From the keyboard: the arrow keys move the outline, Return or Space plays,
/// and ⌘Delete asks to remove an added reel. Each cover is one accessibility element with its own actions.
struct ShelfGrid: View {
    @ObservedObject var library: Library
    let items: [ShelfItem]
    @FocusState private var focused: Bool
    static let tileWidth: CGFloat = 200, spacing: CGFloat = 24, padding: CGFloat = 24
    private let columns = [GridItem(.adaptive(minimum: tileWidth, maximum: tileWidth + 20), spacing: spacing, alignment: .top)]

    var body: some View {
        GeometryReader { geo in
            ScrollViewReader { scroller in
                ScrollView {
                    LazyVGrid(columns: columns, alignment: .leading, spacing: 22) {
                        ForEach(items) { item in
                            ShelfTile(item: item, focused: focused && library.focusedID == item.id)
                                .id(item.id)
                                .onTapGesture { library.play(item) }
                                .contextMenu {
                                    Button("Play") { library.play(item) }
                                    if item.removable {
                                        Divider()
                                        Button("Remove from Library…") { library.askToRemove(item) }
                                    }
                                }
                                .accessibilityAction { library.play(item) }
                                .accessibilityAction(named: "Play") { library.play(item) }
                                .modifier(RemoveAction(item: item, library: library))
                        }
                    }
                    .padding(Self.padding)
                }
                .focusable()
                .focusEffectDisabled()
                .focused($focused)
                .onAppear { focused = true }
                .onKeyPress(.leftArrow) { move(-1, scroller) }
                .onKeyPress(.rightArrow) { move(1, scroller) }
                .onKeyPress(.upArrow) { move(-columnCount(geo.size.width), scroller) }
                .onKeyPress(.downArrow) { move(columnCount(geo.size.width), scroller) }
                .onKeyPress(.return) { playFocused() }
                .onKeyPress(.space) { playFocused() }
                .onKeyPress(keys: [.delete]) { press in
                    guard press.modifiers.contains(.command), let item = focusedItem, item.removable else { return .ignored }
                    library.askToRemove(item)
                    return .handled
                }
            }
        }
    }

    private var focusedItem: ShelfItem? { items.first { $0.id == library.focusedID } }

    private func columnCount(_ width: CGFloat) -> Int {
        max(1, Int((width - 2 * Self.padding + Self.spacing) / (Self.tileWidth + Self.spacing)))
    }

    private func move(_ by: Int, _ scroller: ScrollViewProxy) -> KeyPress.Result {
        guard !items.isEmpty else { return .ignored }
        let here = items.firstIndex { $0.id == library.focusedID }
        let next = here.map { min(max(0, $0 + by), items.count - 1) } ?? 0
        library.focusedID = items[next].id
        withAnimation(.easeInOut(duration: 0.15)) { scroller.scrollTo(items[next].id) }
        return .handled
    }

    private func playFocused() -> KeyPress.Result {
        guard let item = focusedItem else { return .ignored }
        library.play(item)
        return .handled
    }
}

/// The named VoiceOver action "Remove from Library", on added reels only.
struct RemoveAction: ViewModifier {
    let item: ShelfItem
    let library: Library
    func body(content: Content) -> some View {
        if item.removable {
            content.accessibilityAction(named: "Remove from Library") { library.askToRemove(item) }
        } else {
            content
        }
    }
}

/// One reel: its cover, title, lengths, and the "Not from Big Shame Software" mark when it applies.
struct ShelfTile: View {
    let item: ShelfItem
    let focused: Bool
    @Environment(\.displayScale) private var scale
    @State private var image: CGImage? = nil
    static let cover = CGSize(width: ShelfGrid.tileWidth, height: ShelfGrid.tileWidth * 0.6)

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ZStack {
                Rectangle().fill(Color(nsColor: .quaternaryLabelColor))
                if let image {
                    Image(decorative: image, scale: scale).resizable().interpolation(.high).aspectRatio(contentMode: .fill)
                } else {
                    ProgressView().controlSize(.small)
                }
            }
            .frame(width: Self.cover.width, height: Self.cover.height)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4)
                .strokeBorder(focused ? Color.accentColor : Color(nsColor: .separatorColor), lineWidth: focused ? 3 : 1))
            .shadow(color: .black.opacity(0.18), radius: 3, y: 2)
            Text(item.title)
                .font(.headline)
                .lineLimit(2)
                .frame(width: Self.cover.width, alignment: .leading)
            Text(item.lengthsLine)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if item.outside {
                Label("Not from Big Shame Software", systemImage: "exclamationmark.triangle")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: Self.cover.width, alignment: .topLeading)
        .contentShape(Rectangle())
        .task(id: ShelfCovers.key(item)) {
            let px = CGSize(width: Self.cover.width * scale, height: Self.cover.height * scale)
            image = await ShelfCovers.shared.image(item, pixels: px)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.title)
        .accessibilityValue(accessibleValue)
        .accessibilityHint("Plays the \(item.lengths.first?.lowercased() ?? "reel")")
        .accessibilityAddTraits(focused ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("library.reel.\(item.id)")
        .help(item.title)
    }

    private var accessibleValue: String {
        var parts = [item.kind == .added ? "Added" : "Comes with Staged", "Lengths: " + item.lengths.joined(separator: ", ")]
        if item.outside { parts.append("Not from Big Shame Software") }
        return parts.joined(separator: ". ")
    }
}

// MARK: covers

/// The covers, bounded in memory and kept on disk. An added reel's cover.png is read downsampled to the tile's size
/// (Image I/O thumbnail, off the main thread). A bundled reel has no cover, so its first scene is drawn by StageCore,
/// one at a time on the main thread (the engine isn't thread-safe, and the player draws there too), and kept in the
/// Caches folder under the reel's SHA-256 and the app's build, so it is drawn once.
final class ShelfCovers {
    static let shared = ShelfCovers()
    private let memory = NSCache<NSString, CGImageBox>()
    private let folder: URL?
    private var drawing = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    final class CGImageBox { let image: CGImage; init(_ i: CGImage) { image = i } }

    init() {
        memory.totalCostLimit = 48 * 1024 * 1024
        memory.countLimit = 400
        folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent(Bundle.main.bundleIdentifier ?? "Staged", isDirectory: true)
            .appendingPathComponent("Covers", isDirectory: true)
    }

    /// An item's cover changes with its version (an update brings its own cover).
    static func key(_ item: ShelfItem) -> String { "\(item.id)#\(item.version ?? 0)" }

    @MainActor
    func image(_ item: ShelfItem, pixels: CGSize) async -> CGImage? {
        let key = "\(Self.key(item))|\(Int(pixels.width))" as NSString
        if let hit = memory.object(forKey: key) { return hit.image }
        let maxSide = max(pixels.width, pixels.height)
        let img: CGImage?
        if let cover = item.cover {
            img = await Task.detached(priority: .userInitiated) { Self.thumbnail(cover, maxSide) }.value
        } else {
            img = await bundledCover(item, maxSide)
        }
        if let img { memory.setObject(CGImageBox(img), forKey: key, cost: img.bytesPerRow * img.height) }
        return img
    }

    /// A downsampled picture from a file: never the whole PNG at full size.
    static func thumbnail(_ url: URL, _ maxSide: CGFloat) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                     kCGImageSourceThumbnailMaxPixelSize: Int(maxSide.rounded(.up)),
                                     kCGImageSourceCreateThumbnailWithTransform: true,
                                     kCGImageSourceShouldCacheImmediately: true]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    }

    @MainActor
    private func bundledCover(_ item: ShelfItem, _ maxSide: CGFloat) async -> CGImage? {
        let reel = item.reel
        let digest = await Task.detached(priority: .utility) { Self.digest(reel) }.value
        guard let digest else { return nil }
        let file = folder?.appendingPathComponent("\(digest).png")
        if let file, FileManager.default.fileExists(atPath: file.path) {
            if let img = await Task.detached(priority: .userInitiated, operation: { Self.thumbnail(file, maxSide) }).value { return img }
        }
        // one draw at a time; each waits its turn and yields between draws so the window stays responsive
        while drawing { await withCheckedContinuation { waiting.append($0) } }
        drawing = true
        defer {
            drawing = false
            if !waiting.isEmpty { waiting.removeFirst().resume() }
        }
        await Task.yield()
        let drawn: CGImage? = autoreleasepool { ReelShelf.firstScene(of: reel, width: 640) }
        guard let drawn else { return nil }
        if let file, let folder {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            if let dest = CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil) {
                CGImageDestinationAddImage(dest, drawn, nil)
                CGImageDestinationFinalize(dest)
            }
        }
        return drawn
    }

    /// The reel's SHA-256 plus the app's build: a changed reel or a new build draws the cover again.
    static func digest(_ reel: URL) -> String? {
        guard let data = try? Data(contentsOf: reel, options: .mappedIfSafe) else { return nil }
        var h = SHA256()
        h.update(data: data)
        h.update(data: Data((Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0").utf8))
        return h.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: menus

/// File ▸ Add Reel… and Remove from Library…; View ▸ Show Library.
struct LibraryCommands: Commands {
    @ObservedObject var library: Library
    @ObservedObject var player: Player

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Divider()
            Button("Add Reel…") { library.showAddPanel() }
                .keyboardShortcut("a", modifiers: [.command, .shift])
                .disabled(library.busy != nil)
            Button("Remove from Library…") { if let i = focusedAdded { library.askToRemove(i) } }
                .disabled(!player.onShelf || focusedAdded == nil)
        }
        CommandGroup(before: .toolbar) {
            Button("Show Library") { player.onShelf = true }
                .keyboardShortcut("l", modifiers: [.command, .shift])
                .disabled(player.onShelf)
            Divider()
        }
    }

    private var focusedAdded: ShelfItem? {
        library.shown.first { $0.id == library.focusedID && $0.removable }
    }
}

#if DEBUG
extension Library {
    /// Debug only, for the screenshots and the scripted check: `--library-show all|added|bundled`,
    /// `--library-focus <item id>`, `--library-ask-remove <item id>`, `--library-add <path>` (the same path as
    /// File ▸ Add Reel…), `--library-remove <item id>` (removes without asking), `--library-play <item id>`.
    func applyLaunchArguments() {
        let a = CommandLine.arguments
        func value(_ k: String) -> String? { a.firstIndex(of: k).flatMap { a.count > $0 + 1 ? a[$0 + 1] : nil } }
        if let s = value("--library-show"), let c = Collection(rawValue: s) { collection = c }
        if let f = value("--library-focus") { focusedID = f }
        if let p = value("--library-add") { add(URL(fileURLWithPath: p)) }
        if let r = value("--library-remove"), let item = items.first(where: { $0.id == r }) { remove(item) }
        if let r = value("--library-ask-remove"), let item = items.first(where: { $0.id == r }) { askToRemove(item) }
        if let p = value("--library-play"), let item = items.first(where: { $0.id == p }) { play(item) }
    }
}
#endif
