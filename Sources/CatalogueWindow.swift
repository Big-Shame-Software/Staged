import SwiftUI
import AppKit
import StageCore

// Window ▸ Catalogue (⇧⌘C, G3, D-0044): every drawing Staged ships with, and the stock that added reels bring, so
// folks can see what a reel can be made from. A sidebar of groups, a grid of drawings, the chosen drawing in an
// inspector, and a search by name. It reads only: the bundled catalogue, and the pack store's index through
// PackStore.stockByPack(root:). A pack's specific drawings never appear here. Meaning is never shown by colour alone:
// each "can use" or "example" is a symbol and words.

/// What the window shows. It is read again each time the window is shown, so reels added meanwhile appear; the old
/// list stays on screen until the new one is ready.
final class CatalogueModel: ObservableObject {
    @Published private(set) var browser = CatalogueBrowser(groups: [])
    @Published private(set) var loaded = false
    @Published var groupID: String? = nil { didSet { dropHiddenSelection() } }
    @Published var drawingKey: String? = nil
    @Published var query = "" { didSet { dropHiddenSelection() } }

    /// The chosen drawing is let go once the grid no longer shows it (another group, or a search that leaves it out).
    private func dropHiddenSelection() {
        guard let k = drawingKey, loaded else { return }
        if !shownGroups.contains(where: { $0.drawings.contains { $0.id == k } }) { drawingKey = nil }
    }

    /// The group shown when no reels have been added; it holds the empty-state note.
    static let noReelsID = "reels:none"

    /// The bundled house folder: Contents/Resources holds catalogue/ and productions/ (D-0037).
    static var houseFolder: URL? { Bundle.main.resourceURL }

    /// The pack store; in Debug builds `--catalogue-root <folder>` points at another store (a test one).
    static var storeRoot: URL? {
        #if DEBUG
        let a = CommandLine.arguments
        if let i = a.firstIndex(of: "--store"), a.count > i + 1 { return URL(fileURLWithPath: a[i + 1], isDirectory: true) }
        if let i = a.firstIndex(of: "--catalogue-root"), a.count > i + 1 { return URL(fileURLWithPath: a[i + 1], isDirectory: true) }
        #endif
        return PackStore.applicationSupportRoot()
    }

    func load() {
        guard let house = Self.houseFolder else { loaded = true; return }
        let store = Self.storeRoot
        DispatchQueue.global(qos: .userInitiated).async {
            let b = CatalogueBrowser.load(house: house, store: store)
            DispatchQueue.main.async {
                self.browser = b
                self.loaded = true
                self.dropHiddenSelection()
                if self.groupID == nil || (!b.groups.contains { $0.id == self.groupID } && self.groupID != Self.noReelsID) {
                    self.groupID = b.groups.first?.id
                }
                self.applyLaunchArguments()
            }
        }
    }

    /// The groups the grid shows: the chosen one, or while searching every group with a match.
    var shownGroups: [CatalogueGroup] {
        if !query.trimmingCharacters(in: .whitespaces).isEmpty { return browser.search(query) }
        return browser.groups.filter { $0.id == groupID }
    }

    var searching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    var selected: CatalogueDrawing? {
        guard let k = drawingKey else { return nil }
        return browser.groups.lazy.flatMap(\.drawings).first { $0.id == k }
    }

    private func applyLaunchArguments() {
        #if DEBUG
        let a = CommandLine.arguments
        func value(_ flag: String) -> String? { a.firstIndex(of: flag).flatMap { a.count > $0 + 1 ? a[$0 + 1] : nil } }
        if let g = value("--catalogue-group") { groupID = g }
        if let q = value("--catalogue-search") { query = q }
        if let d = value("--catalogue-select") {
            let all = browser.groups.flatMap(\.drawings)
            drawingKey = (all.first { $0.drawingID == d && $0.groupID == groupID } ?? all.first { $0.drawingID == d })?.id
            if let k = drawingKey, !searching, let g = all.first(where: { $0.id == k })?.groupID { groupID = g }
        }
        #endif
    }
}

/// Thumbnails, drawn on first sight and kept in a bounded cache (swift-mac-memory rule 14). Drawing runs one at a time
/// off the main thread. A tile that scrolls away before its turn cancels its job, so a fast scroll leaves no backlog,
/// and the cache gives memory back under pressure. The key holds the file's modification date, so a changed file is
/// drawn again.
final class CatalogueThumbnails: @unchecked Sendable {
    static let shared = CatalogueThumbnails()
    private let cache: NSCache<NSString, CGImageBox> = {
        let c = NSCache<NSString, CGImageBox>()
        c.totalCostLimit = 64 << 20                   // 64 MB of pixels
        c.countLimit = 1200
        return c
    }()
    private let queue = DispatchQueue(label: "catalogue.thumbnails", qos: .userInitiated)

    final class CGImageBox { let image: CGImage; init(_ i: CGImage) { image = i } }

    func cached(_ file: URL, pixels: CGSize) -> CGImage? { cache.object(forKey: key(file, pixels))?.image }

    func image(_ file: URL, pixels: CGSize) async -> CGImage? {
        if let c = cached(file, pixels: pixels) { return c }
        let job = Job()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { cont in
                queue.async {
                    guard !job.isCancelled else { cont.resume(returning: nil); return }
                    let img: CGImage? = autoreleasepool {
                        guard let r = CatalogueBrowser.readRecipe(file) else { return nil }
                        return CatalogueBrowser.picture(r, pixels: pixels)
                    }
                    if let img { self.cache.setObject(CGImageBox(img), forKey: self.key(file, pixels), cost: img.bytesPerRow * img.height) }
                    cont.resume(returning: img)
                }
            }
        } onCancel: { job.cancel() }
    }

    /// A queued drawing job; cancelled when the view that asked for it goes away.
    private final class Job: @unchecked Sendable {
        private let lock = NSLock()
        private var cancelled = false
        func cancel() { lock.lock(); cancelled = true; lock.unlock() }
        var isCancelled: Bool { lock.lock(); defer { lock.unlock() }; return cancelled }
    }

    private func key(_ file: URL, _ px: CGSize) -> NSString {
        let date = (try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)?.timeIntervalSince1970 ?? 0
        return "\(Int(px.width))x\(Int(px.height)) \(date) \(file.path)" as NSString
    }
}

/// The house paper the drawings are drawn on (HouseStyle's strips), so a drawing looks as it does in a reel.
let housePaper = Color(red: 0xf4 / 255.0, green: 0xef / 255.0, blue: 0xe1 / 255.0)

struct CatalogueView: View {
    @ObservedObject var model: CatalogueModel

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 200, ideal: 240, max: 340)
        } detail: {
            content
                .inspector(isPresented: .constant(true)) {
                    CatalogueInspector(drawing: model.selected)
                        .inspectorColumnWidth(min: 300, ideal: 310, max: 420)
                }
        }
        .searchable(text: $model.query, placement: .toolbar, prompt: "Search by name")
        .navigationTitle("Catalogue")
        .frame(minWidth: 820, minHeight: 520)
    }

    private var sidebar: some View {
        List(selection: Binding(get: { model.searching ? nil : model.groupID },
                                set: { if let v = $0 { model.groupID = v; model.query = "" } })) {
            ForEach(CatalogueGroup.Section.allCases, id: \.self) { section in
                Section(section.title) {
                    let groups = model.browser.groups(in: section)
                    ForEach(groups) { g in
                        Label(g.title, systemImage: Self.symbol(for: g))
                            .badge(g.drawings.count)
                            .tag(g.id)
                            .accessibilityLabel("\(g.title), \(g.drawings.count) drawings")
                            .accessibilityIdentifier("catalogue.group.\(g.id)")
                    }
                    if section == .fromReels && groups.isEmpty && model.loaded {
                        Label("No reels added yet", systemImage: "tray")
                            .foregroundStyle(.secondary)
                            .tag(CatalogueModel.noReelsID)
                            .accessibilityIdentifier("catalogue.group.none")
                    }
                }
            }
        }
        .listStyle(.sidebar)
    }

    static func symbol(for g: CatalogueGroup) -> String {
        switch g.section {
        case .fromReels: return "film.stack"
        case .productions: return "theatermasks"
        case .houseStock:
            switch g.id {
            case "stock:settings": return "tree"
            case "stock:interiors": return "sofa"
            case "stock:animals": return "pawprint"
            default: return "square.grid.2x2"
            }
        }
    }

    @ViewBuilder private var content: some View {
        if !model.loaded {
            ProgressView("Reading the catalogue…")
        } else if !model.searching && model.groupID == CatalogueModel.noReelsID {
            ContentUnavailableView {
                Label("No stock from reels yet", systemImage: "film.stack")
            } description: {
                Text("Reels you add will bring their stock drawings here, ready to use in reels of your own. Until then, the house stock is yours to use.")
            }
            .accessibilityIdentifier("catalogue.emptyReels")
        } else if model.searching && model.shownGroups.isEmpty {
            ContentUnavailableView.search(text: model.query)
        } else {
            CatalogueGrid(model: model, groups: model.shownGroups)
        }
    }
}

/// The drawings of the groups shown, as tiles; a production's drawings are split by kind.
struct CatalogueGrid: View {
    @ObservedObject var model: CatalogueModel
    let groups: [CatalogueGroup]
    private let columns = [GridItem(.adaptive(minimum: 132, maximum: 160), spacing: 14)]

    /// One run of tiles under a heading: a group's drawings of one kind. The group's own heading goes on its first run.
    private struct Run: Identifiable {
        let group: CatalogueGroup
        let kind: String
        let first: Bool
        var id: String { group.id + "/" + kind }
    }

    private var runs: [Run] {
        groups.flatMap { g in kinds(g).enumerated().map { Run(group: g, kind: $1, first: $0 == 0) } }
    }

    var body: some View {
        ScrollView {
            // one lazy grid with a section per run, so only the tiles in view are made and drawn
            LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
                ForEach(runs) { run in
                    Section {
                        ForEach(run.group.drawings.filter { $0.source == run.kind }) { d in
                            CatalogueTile(drawing: d, selected: model.drawingKey == d.id)
                                .onTapGesture { model.drawingKey = d.id }
                        }
                    } header: {
                        VStack(alignment: .leading, spacing: 6) {
                            if run.first { header(run.group) }
                            if run.group.section == .productions || model.searching {
                                Text(CatalogueBrowser.sourceTitle(run.kind))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, run.first ? 10 : 4)
                    }
                }
            }
            .padding(20)
        }
    }

    private func kinds(_ g: CatalogueGroup) -> [String] {
        var seen: [String] = []
        for d in g.drawings where !seen.contains(d.source) { seen.append(d.source) }
        return seen
    }

    @ViewBuilder private func header(_ g: CatalogueGroup) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(model.searching ? "\(g.section.title): \(g.title)" : g.title)
                .font(.title2.weight(.semibold))
            switch g.section {
            case .houseStock:
                Label("House stock: use these in any reel you make.", systemImage: "checkmark.circle")
            case .fromReels:
                Label("Stock this reel added: use these in any reel you make.", systemImage: "checkmark.circle")
            case .productions:
                Label("Examples of the house style. These drawings belong to \(g.title); reels you make use stock instead.",
                      systemImage: "eye")
            }
        }
        .foregroundStyle(.primary)
        .padding(.top, 4)
    }
}

/// One drawing: its picture on house paper and its name. Chosen tiles get a thick outline, not just a colour.
struct CatalogueTile: View {
    let drawing: CatalogueDrawing
    let selected: Bool
    @Environment(\.displayScale) private var scale
    @State private var image: CGImage? = nil
    static let picture = CGSize(width: 132, height: 112)

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 8).fill(housePaper)
                if let image {
                    Image(decorative: image, scale: scale).resizable().interpolation(.high)
                } else {
                    ProgressView().controlSize(.small)
                }
            }
            .frame(width: Self.picture.width, height: Self.picture.height)
            .overlay(RoundedRectangle(cornerRadius: 8)
                .strokeBorder(selected ? Color.accentColor : Color(nsColor: .separatorColor), lineWidth: selected ? 3 : 1))
            Text(drawing.name)
                .font(.callout)
                .lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.center)
                .frame(width: Self.picture.width)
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
        .accessibilityValue(drawing.use == .stock ? "Stock" : "Example")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("catalogue.drawing.\(drawing.drawingID)")
    }
}

/// The chosen drawing, larger, with its id (copyable: a reel names drawings by id), kind, size and licence.
struct CatalogueInspector: View {
    let drawing: CatalogueDrawing?
    @Environment(\.displayScale) private var scale
    @State private var image: CGImage? = nil
    @State private var licence: String? = nil
    @State private var copied = false
    static let picture = CGSize(width: 260, height: 240)

    var body: some View {
        if let d = drawing {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10).fill(housePaper)
                        if let image { Image(decorative: image, scale: scale).resizable().interpolation(.high) }
                    }
                    .frame(width: Self.picture.width, height: Self.picture.height)
                    .accessibilityLabel("Drawing of \(d.name)")
                    Text(d.name).font(.title2.weight(.semibold)).textSelection(.enabled)
                    useLine(d)
                    Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 8) {
                        GridRow {
                            Text("ID").foregroundStyle(.secondary)
                            VStack(alignment: .leading, spacing: 6) {
                                Text(d.drawingID).font(.body.monospaced()).textSelection(.enabled)
                                    .accessibilityIdentifier("catalogue.inspector.id")
                                if d.use == .stock { Button {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(d.drawingID, forType: .string)
                                    copied = true
                                } label: {
                                    Label(copied ? "Copied" : "Copy ID", systemImage: copied ? "checkmark" : "doc.on.doc")
                                }
                                .accessibilityIdentifier("catalogue.inspector.copy") }
                            }
                        }
                        GridRow {
                            Text("Kind").foregroundStyle(.secondary)
                            Text(kind(d))
                        }
                        if let s = d.size {
                            GridRow {
                                Text("Size").foregroundStyle(.secondary)
                                Text("\(Int(s.width.rounded())) × \(Int(s.height.rounded())) house units")
                            }
                        }
                        GridRow {
                            Text("From").foregroundStyle(.secondary)
                            Text(from(d))
                        }
                        if let licence {
                            GridRow {
                                Text("Licence").foregroundStyle(.secondary)
                                Text(licence).textSelection(.enabled)
                            }
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .task(id: d.id) {
                copied = false
                image = nil
                licence = nil
                let file = d.file
                // each result lands only while this drawing is still the chosen one (a newer choice cancels this task)
                let l = await Task.detached { CatalogueBrowser.readRecipe(file)?.licence }.value
                guard !Task.isCancelled else { return }
                licence = l
                let img = await CatalogueThumbnails.shared.image(file, pixels: CGSize(width: Self.picture.width * scale,
                                                                                        height: Self.picture.height * scale))
                guard !Task.isCancelled else { return }
                image = img
            }
        } else {
            ContentUnavailableView("No drawing chosen", systemImage: "hand.point.up.left",
                                   description: Text("Choose a drawing to see its name, ID and size."))
        }
    }

    @ViewBuilder private func useLine(_ d: CatalogueDrawing) -> some View {
        switch d.use {
        case .stock:
            Label("Stock: you can use it in a reel.", systemImage: "checkmark.circle")
                .accessibilityIdentifier("catalogue.inspector.use")
        case .example(let production):
            Label("Example only: drawn for \(production).", systemImage: "eye")
                .accessibilityIdentifier("catalogue.inspector.use")
        }
    }

    func kind(_ d: CatalogueDrawing) -> String {    // the inspector's Kind; the release checks' driver logs it (AC3)
        let source = CatalogueBrowser.sourceTitle(d.source)
        guard let shape = d.shape, !shape.isEmpty else { return source }
        return "\(source) (\(shape))"
    }

    private func from(_ d: CatalogueDrawing) -> String {
        if d.groupID.hasPrefix("stock:") { return "House stock, bundled with Staged" }
        if d.groupID.hasPrefix("pack:") { return "Stock from an added reel" }
        if case .example(let p) = d.use { return "The house production \(p)" }
        return ""
    }
}

/// Window ▸ Catalogue. One window, made the first time and kept; its toolbar (the search field) and title come from
/// the SwiftUI view through the hosting controller.
enum CatalogueWindow {
    private static var window: NSWindow?
    static let model = CatalogueModel()             // the release checks' driver reads it (AC3)

    static func show() {
        model.load()
        if window == nil {
            let host = NSHostingController(rootView: CatalogueView(model: model))
            host.sceneBridgingOptions = [.toolbars, .title]
            let w = NSWindow(contentViewController: host)
            w.styleMask = [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView]
            w.title = "Catalogue"
            w.isReleasedWhenClosed = false
            w.setContentSize(NSSize(width: 1180, height: 760))
            if !Remembered.isolated { w.setFrameAutosaveName("Catalogue") }   // AC1: no saved frame in an isolated run
            w.identifier = NSUserInterfaceItemIdentifier("catalogue")
            if w.frame.origin == .zero { w.center() }
            window = w
        }
        window?.makeKeyAndOrderFront(nil)
    }

    #if DEBUG
    /// Debug only: `Staged --catalogue` opens this window at launch, in front. With `--catalogue-root`,
    /// `--catalogue-group`, `--catalogue-search` and `--catalogue-select` (CatalogueModel) it sets up the shots for the
    /// owner's Lightbox deck, which are taken of this window alone.
    static func launchIfAsked() {
        guard CommandLine.arguments.contains("--catalogue") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { NSApp.activate(); show() }
    }
    #endif
}
