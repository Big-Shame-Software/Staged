import SwiftUI
import AppKit
import UniformTypeIdentifiers
import StageCore
#if DEBUG
@_spi(StagedDebug) import StageCore
#endif
import BSSFeedback

// Staged: the app. One window plays a reel (the bundled first reel, or a staging file the owner opens): a reel list
// with titles and credits, a scene list, play and pause, a scrub bar with scene ticks, speeds from 0.5x to 4x, a reading speed for the words (RT1), previous and
// next scene, and a shot (wide, middle, close, or the scene's own). Keys and menu items carry the same shortcuts. Every
// control has an accessibility label and a stable identifier. Settings, Help, Credits and About sit beside it. The drawing
// and the staging road are StageCore; no story content lives in the app.

/// One player for the window and the menus, so both show and change the same state.
let player = Player()

#if DEBUG
/// Debug only: the event log. Each line is a time, the source of the action (key, button, scrub, menu, selftest), the action,
/// and the clock. It goes to stdout, and to the file named by `--log <path>` when one is given.
let debugLogPath: String? = {
    let a = CommandLine.arguments
    guard let i = a.firstIndex(of: "--log"), a.count > i + 1 else { return nil }
    return a[i + 1]
}()

func debugLog(_ line: @autoclosure () -> String) {
    let s = String(format: "%.3f ", Date().timeIntervalSince1970) + line() + "\n"
    print(s, terminator: "")
    fflush(stdout)
    guard let p = debugLogPath else { return }
    if let h = FileHandle(forWritingAtPath: p) {
        h.seekToEndOfFile()
        h.write(Data(s.utf8))
        h.closeFile()
    } else {
        try? s.write(toFile: p, atomically: false, encoding: .utf8)
    }
}
#else
@inline(__always) func debugLog(_ line: @autoclosure () -> String) {}
#endif

@main
struct StagedApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        // the reel maker's document controller (RM1, D-0061): the first one made is NSDocumentController.shared
        _ = ReelDocumentController()
        if !(NSDocumentController.shared is ReelDocumentController) { debugLog("maker: the document controller was made before the reel maker's") }
        assert(NSDocumentController.shared is ReelDocumentController, "the reel maker's document controller must be the shared one")
        // a reel with no catalogue of its own draws from the Mac's: the bundled house stock, then the packs' (RM1)
        HouseReel.catalogues = HouseReel.macCatalogues(resources: Bundle.main.resourceURL, store: Library.storeRoot)
        // Space and the plain arrow keys reach the window before any focused control (the scene list takes arrows for its
        // own selection, a button takes space), so the transport keys are read here. Keys with a modifier pass through.
        // Only in the player's own window: a space or an arrow typed in another window belongs to that window.
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            guard !player.onShelf, let main = player.window, event.window === main else { return event }
            // ⇧Space, with step-through on: Last Words, back a line (ST1, D-0095)
            if mods == .shift, event.keyCode == 49, player.stepThrough { player.back("key"); return nil }
            guard mods.isEmpty else { return event }
            switch event.keyCode {
            case 49:                                                // space; with step-through on, it moves the words on (SP1)
                if player.stepThrough { player.press("key") } else { player.togglePlay("key") }
                return nil
            case 123: player.step(by: -1, "key"); return nil       // left arrow: previous scene
            case 124: player.step(by: 1, "key"); return nil        // right arrow: next scene
            default: return event
            }
        }
        #if DEBUG
        Remembered.isolateWindows()                         // `--isolated` (AC1): before any window, and quits without --store
        // an export's working folder, as it is made and removed: release check 10 watches the one named here (VT1b, D-0096)
        VideoExport.workFolderEvents = { e in
            switch e {
            case .made(let u, let fallback):
                if fallback { debugLog("video: working folder fallback \(u.path) (the item replacement folder couldn't be made)") }
                debugLog("video: working folder made \(u.path)")
            case .removed(let u):
                debugLog("video: working folder removed \(u.path)")
            }
        }
        if CommandLine.arguments.contains("--ax-dump") { AXDump.start() }
        else if CommandLine.arguments.contains("--selftest") { SelfTest.start() }
        else if CommandLine.arguments.contains("--end-probe") { EndProbe.start() }
        CatalogueWindow.launchIfAsked()
        GetMoreReelsWindow.launchIfAsked()
        ReadingTestWindow.launchIfAsked()
        WebExport.applyLaunchArguments()
        VideoExporter.applyLaunchArguments()
        ReelMakerDocument.applyLaunchArguments()
        CheckDriver.launchIfAsked()                         // the release checks' driver (AC3)
        #endif
    }

    var body: some Scene {
        // One window: a file opened from Finder, the Dock or Open is shown in this window, not in a new one.
        // It opens on the library (G1, D-0045); choosing a reel shows the player.
        Window("Staged", id: "main") {
            RootView(player: player, library: library)
        }
        .defaultSize(width: 1280, height: 800)
        .commands { ReelMakerCommands() }
        .commands { ReelCommands(player: player) }
        .commands { LibraryCommands(library: library, player: player) }
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Staged") { AboutWindow.show() }
            }
            // Window ▸ Catalogue: what a reel can be made from (G3, D-0044)
            CommandGroup(before: .windowList) {
                Button("Catalogue") { CatalogueWindow.show() }
                    .keyboardShortcut("c", modifiers: [.command, .shift])
                Divider()
            }
            CommandGroup(replacing: .help) {
                Button("Staged Help") { HelpWindow.show() }
                    .keyboardShortcut("?", modifiers: .command)
                Button("Credits") { HelpWindow.showCredits() }
            }
        }
        // Help ▸ Report an Issue…: a prefilled GitHub issue with the app and macOS versions (FB1)
        .commands { FeedbackCommands(repository: "Big-Shame-Software/Staged") }
        .commands { PlaybackCommands(player: player) }
        .commands { ExportCommands(player: player, library: library, export: webExport, video: videoExport) }
        Settings {
            SettingsView()
        }
    }
}

/// With step-through on (SP1), a click on the picture does what Space does. Off, nothing is added to the picture.
struct StepClick: ViewModifier {
    let on: Bool
    let action: () -> Void
    func body(content: Content) -> some View {
        if on { content.contentShape(Rectangle()).onTapGesture(perform: action) } else { content }
    }
}

/// The Playback menu. Its Space and arrow shortcuts work only while the player's window is the key window: a menu
/// shortcut with no modifier would otherwise take those keys from a text field in another window.
struct PlaybackCommands: Commands {
    @ObservedObject var player: Player

    var body: some Commands {
        CommandMenu("Playback") {
            if player.stepThrough {
                // step-through (SP1): Space moves the words on; with no words up it plays and pauses as before
                Button(player.held ? "Next Words" : player.playing ? "Pause" : "Play") { player.press("menu") }
                    .keyboardShortcut(.space, modifiers: [])
                    .disabled(!player.windowIsKey || player.onShelf)
                // back a line (ST1, D-0095)
                Button("Last Words") { player.back("menu") }
                    .keyboardShortcut(.space, modifiers: .shift)
                    .disabled(!player.windowIsKey || player.onShelf)   // with nowhere to go back to, it does nothing
            } else {
                Button(player.playing ? "Pause" : "Play") { player.togglePlay("menu") }
                    .keyboardShortcut(.space, modifiers: [])
                    .disabled(!player.windowIsKey || player.onShelf)
            }
            Divider()
            Button("Previous Scene") { player.step(by: -1, "menu") }
                .keyboardShortcut(.leftArrow, modifiers: [])
                .disabled(!player.windowIsKey || player.onShelf)
            Button("Next Scene") { player.step(by: 1, "menu") }
                .keyboardShortcut(.rightArrow, modifiers: [])
                .disabled(!player.windowIsKey || player.onShelf)
            Divider()
            Button("Wide Shot") { player.setShot(.wide, "menu") }
                .keyboardShortcut("1", modifiers: .command)
                .disabled(player.onShelf)
            Button("Middle Shot") { player.setShot(.middle, "menu") }
                .keyboardShortcut("2", modifiers: .command)
                .disabled(player.onShelf)
            Button("Close Shot") { player.setShot(.close, "menu") }
                .keyboardShortcut("3", modifiers: .command)
                .disabled(player.onShelf)
            Button("Scene's Own Shot") { player.setShot(nil, "menu") }
                .keyboardShortcut("0", modifiers: .command)
                .disabled(player.onShelf)
            Divider()
            // the reading speed (RT1): one setting for every reel, the same as in Settings
            Picker("Reading Speed", selection: Binding(get: { player.readingSpeed }, set: { player.setReadingSpeed($0, "menu") })) {
                ForEach(ReadingSpeed.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            // step-through reading (SP1, D-0075): no shortcut, since the free ones are standard macOS shortcuts
            Toggle("Step Through Words", isOn: Binding(get: { player.stepThrough }, set: { player.setStepThrough($0, "menu") }))
        }
    }
}

/// Settings (⌘,): the reading speed (Standard by default) and keeping the playback speed (off by default).
struct SettingsView: View {
    @AppStorage(keepSpeedKey) private var savedKeepSpeed = false
    @State private var sessionKeepSpeed = Remembered.sessionKeepSpeed   // set only in a muted run (AC1)
    @ObservedObject private var reading = player

    /// The setting as shown: saved as before in a normal run; for this run only in a muted one (`Remembered.setKeepSpeed`).
    private var keepSpeed: Binding<Bool> {
        Binding(get: { sessionKeepSpeed ?? savedKeepSpeed }, set: { v in
            if Remembered.muted { Remembered.setKeepSpeed(v); sessionKeepSpeed = v } else { savedKeepSpeed = v }
        })
    }

    var body: some View {
        Form {
            Picker("Reading speed", selection: Binding(get: { reading.readingSpeed }, set: { reading.setReadingSpeed($0, "settings") })) {
                ForEach(ReadingSpeed.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .accessibilityIdentifier("settings.readingSpeed")
            Text("How long balloons, captions and title cards stay. Slower gives the words a quarter more time, Faster a quarter less; anything moving while words are up slows or quickens with them.")
                .font(.caption).foregroundStyle(.secondary)
            Toggle("Step through the words", isOn: Binding(get: { reading.stepThrough }, set: { reading.setStepThrough($0, "settings") }))
                .accessibilityIdentifier("settings.stepThrough")
            Text("Each title card, balloon and caption waits for you to press Space before the next. What moves between the words plays on its own.")
                .font(.caption).foregroundStyle(.secondary)
            Toggle("Keep playback speed when switching reels", isOn: keepSpeed)
                .accessibilityIdentifier("settings.keepSpeed")
        }
        .padding(20)
        .frame(width: 420)
    }
}

/// The film as one timeline: the scenes in file order. The clock runs at the chosen speed and stops at the end.
/// Each action names its source ("key", "button", "menu", "scrub", "selftest") for the debug event log.
/// The setting "Keep playback speed when switching reels" (Settings, ⌘,). Off by default.
let keepSpeedKey = "staged.keepSpeed"

/// Where a reel is listed: the app's own bundled reels, a DEBUG-only test file named by `--reel`, or files the owner opened.
enum ReelSection: Int, CaseIterable {
    case bundled, examples, house, added, test, opened
    var heading: String {
        switch self {
        case .bundled: return "Bundled"
        case .examples: return "Examples"
        case .house: return "House style"
        case .added: return "Added"
        case .test: return "Test (debug only)"
        case .opened: return "Opened"
        }
    }
}

/// One reel in the library: a staging file.
struct ReelEntry: Identifiable {
    let path: String
    let section: ReelSection
    let title: String
    let credit: String
    let recordID: String?            // opened files: the id stored in Remembered
    let bookmark: Data?              // opened files: how to find the file again after a move
    let missing: Bool                // opened file that could not be found at launch
    /// An added reel's length (G2): its pack's title and the length's word, so the window reads
    /// "Plan 9 from Outer Space · Trailer". Nil for every other reel, whose title is the file's own.
    let heading: (title: String, length: String)?
    var id: String { recordID ?? path }
    var bundled: Bool { section == .bundled }
    /// Shipped with the app (the bundled reel or an example): never listed in Open Recent.
    var appOwned: Bool { section == .bundled || section == .examples || section == .house || section == .added }
    /// How this reel is remembered as the last one open. Examples are told apart by their file name, which stays the
    /// same when the app moves.
    var savedKey: String? {
        switch section {
        case .bundled: return "bundled"
        case .examples: return "example:" + (path as NSString).lastPathComponent
        case .house: return recordID ?? "house:" + (path as NSString).lastPathComponent   // a bundled pack: "pack:<id>"
        case .opened, .added: return recordID       // an added reel: "pack:<id>"
        case .test: return nil
        }
    }

    /// A pack's length, as the player opens it (G2). Its first length keeps G1's id, "pack:<id>". An added pack is
    /// listed under Added; a bundled one (P3, D-0048) under House style, where the house reels were.
    init(added item: ShelfItem, _ length: ShelfLength) {
        self.init(path: length.reel.standardizedFileURL.path, section: item.kind == .added ? .added : .house,
                  recordID: ReelShelf.playKey(item, length),
                  heading: (item.title, length.word))
    }

    init(path: String, section: ReelSection, recordID: String? = nil, bookmark: Data? = nil,
         heading: (title: String, length: String)? = nil) {
        self.path = path
        self.section = section
        self.recordID = recordID
        self.bookmark = bookmark
        self.heading = heading
        missing = false
        let t = StageRunner.field("title", path: path)
        if let h = heading { title = "\(h.title) · \(h.length)" } else { title = t.isEmpty ? (path as NSString).lastPathComponent : t }
        credit = StageRunner.field("credit", path: path)
    }

    /// An opened file that is not where it was: greyed in the list, with its name.
    init(missingName: String, path: String, recordID: String, bookmark: Data) {
        self.path = path
        section = .opened
        self.recordID = recordID
        self.bookmark = bookmark
        missing = true
        heading = nil
        title = "Can't find \(missingName)"
        credit = ""
    }
}

/// Drop a file onto the window (or onto a drop target in a Debug self-test). Used by the window and by the self-test.
/// A reel pack is added to the library (G1); any other file opens in the player.
func handleDrop(_ providers: [NSItemProvider], _ p: Player, _ source: String = "drop") -> Bool {
    guard let provider = providers.first else { return false }
    _ = provider.loadObject(ofClass: URL.self) { url, error in
        debugLog("\(source): dropped \(url?.lastPathComponent ?? "no file URL\(error.map { " (\($0.localizedDescription))" } ?? "")")")
        if let url { DispatchQueue.main.async { openAnyFile(url, p, source) } }
    }
    return true
}

/// A file from Finder, the Dock, a drop or Open: a reel pack is added to the library; a reel opens in the player,
/// which is then shown (unless it would not open: its message shows over the library).
func openAnyFile(_ url: URL, _ p: Player, _ source: String) {
    MainWindow.showIfNeeded()
    if isReelPack(url) { library.add(url); return }
    p.openFile(url, source)
    if p.message == nil { p.onShelf = false }
}

/// The one window, opened when a file arrives and it isn't up (OR1). A file given at launch (a Finder double-click with
/// Staged not running) reaches the reel maker's document controller (RM1), and SwiftUI then opens no window of its
/// own: the reel reached the player, but nothing showed it. The open action is SwiftUI's, kept by ReelCommands.
enum MainWindow {
    static var open: OpenWindowAction?

    static func showIfNeeded(tries: Int = 40) {
        DispatchQueue.main.async {
            if let w = player.window, w.isVisible { return }
            guard let open else {
                // at launch the menus (and so the action) may not be made yet: try again shortly, for at most 2 s
                if tries > 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { showIfNeeded(tries: tries - 1) } }
                else { debugLog("open: no window and no way to open one") }
                return
            }
            debugLog("open: the window isn't up, so it is opened")
            open(id: "main")
        }
    }
}

/// The owner's own reel type (declared in project.yml); a plain staging `.json` opens too.
let reelType = UTType(exportedAs: "io.github.big-shame-software.Staged.reel")

/// Opening from the Dock icon, from Finder and from "Open With" comes through here.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        for u in urls { openAnyFile(u, player, "open") }
    }

    /// Quit: text typed in a reel maker window without Return becomes an edit first, so the unsaved-reel prompt sees it.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        for case let d as ReelMakerDocument in NSDocumentController.shared.documents { d.model.commitText() }
        return .terminateNow
    }

    /// No untitled reel at launch or on a Dock click: the window is the shelf (File ▸ New Reel makes one).
    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool { false }

    func applicationWillTerminate(_ notification: Notification) {
        player.persistPosition()
    }
}

/// File ▸ Open… (⌘O), Open Recent and Clear Opened List. Recents are the system's own list (NSDocumentController).
struct ReelCommands: Commands {
    @ObservedObject var player: Player
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        // kept for a file that arrives with no window up (OR1, MainWindow)
        let _ = { MainWindow.open = openWindow }()
        CommandGroup(replacing: .newItem) {
            // the reel maker (RM1, D-0061): a document window for a house reel
            Button("New Reel") { ReelMakerCommands.newReel() }
                .keyboardShortcut("n", modifiers: .command)
            Button("Open in Reel Maker…") { ReelMakerCommands.openInMaker() }
                .keyboardShortcut("o", modifiers: [.command, .option])
            Button("Edit in Reel Maker") { if let url = ReelCommands.editable(player) { ReelMakerCommands.edit(url) } }
                .disabled(ReelCommands.editable(player) == nil)
            Divider()
            Button("Open…") { ReelCommands.showOpenPanel(player) }
                .keyboardShortcut("o", modifiers: .command)
            Menu("Open Recent") {
                ForEach(player.recents, id: \.self) { url in
                    Button(url.lastPathComponent) { openAnyFile(url, player, "recent") }
                }
                Divider()
                Button("Clear Menu") { NSDocumentController.shared.clearRecentDocuments(nil); player.refreshRecents() }
                    .disabled(player.recents.isEmpty)
            }
            Button("Clear Opened List") { player.clearOpened("menu") }
        }
        #if DEBUG
        CommandGroup(after: .help) {
            Button("Reset Staged State") { player.resetAllState() }
            Button("Reading Test…") { ReadingTestWindow.show() }
        }
        #endif
    }

    /// The reel the player shows, if the reel maker can edit it (PM, RM1): a house reel (staging/2) on screen in the
    /// player. A reel in a pack or the app opens too, and saves only as a copy. Nil on the shelf or for a staging/1 reel.
    static func editable(_ p: Player) -> URL? {
        guard !p.onShelf, let c = p.current, !c.missing, c.path.hasSuffix(".reel") else { return nil }
        // the menu is drawn often, so whether a file is a house reel is read once per file
        let house = houseCache[c.path] ?? HouseReel.peekIsHouseReel(c.path)
        houseCache[c.path] = house
        return house ? URL(fileURLWithPath: c.path) : nil
    }
    private static var houseCache: [String: Bool] = [:]

    static func showOpenPanel(_ p: Player) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [reelType, .json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url { openAnyFile(url, p, "open") }
    }
}

final class Player: ObservableObject {
    /// Whether the clock runs. It follows `clock` (HT2) and is set only by `sync()`.
    @Published private(set) var playing = false
    @Published var speed: Double = 1
    /// How long the words stay (RT1, D-0074): Slower and Faster stretch the scene's clock while words are on screen.
    /// One setting for every reel, kept between launches; Standard plays every reel as written.
    @Published private(set) var readingSpeed: ReadingSpeed =
        ReadingSpeed(rawValue: UserDefaults.standard.string(forKey: Remembered.readingSpeedKey) ?? "") ?? .standard
    /// Step-through reading (SP1, D-0075): each card, balloon and caption holds on its last moment until Space. One
    /// setting for every reel, kept between launches; off plays every reel straight through, as before.
    @Published private(set) var stepThrough = UserDefaults.standard.bool(forKey: Remembered.stepThroughKey)
    /// Waiting at a hold: the clock is stopped there, and Space, a click on the picture or Play moves on.
    @Published private(set) var held = false
    /// The open reel's holds at the reading speed in use (none for a reel with no words).
    private(set) var holds = StepHolds.none
    /// The hold the running clock is heading for, with the mode on; the time never reads past it.
    private var pendingHold: Double? = nil
    /// The stop at that hold: `PlayEndTimer` on a copy of the clock whose end is the hold.
    private lazy var holdTimer = PlayEndTimer { [weak self] in self?.stopAtHold() }
    @Published var shot: StageShot? = nil          // nil: each scene's own shot
    @Published private(set) var names: [String] = []
    @Published private(set) var titles: [String] = []
    @Published private(set) var timeline = StageTimeline(durations: [])
    @Published private(set) var error: String? = nil
    @Published private(set) var entries: [ReelEntry] = []
    @Published private(set) var current: ReelEntry? = nil
    @Published private(set) var recents: [URL] = []
    /// A message for the owner (a file that would not open). Shown in an alert; cleared when dismissed.
    @Published var message: String? = nil
    /// The player's window, once it exists, and whether it is the key window.
    weak var window: NSWindow?
    @Published var windowIsKey = true
    /// The window shows the library, not the player (G1). The player's keys and Playback menu wait while it does.
    @Published var onShelf = true {
        didSet { if onShelf && !oldValue && playing { togglePlay("library") } }   // back on the shelf: the reel pauses
    }
    /// The reel clock (HT2, D-0071). Asking it the time changes nothing; `sync()` stops it at the reel's end.
    private var clock = PlayClock(total: 0)
    /// The stop at the reel's end, due when the clock reaches it, whether or not a frame is being drawn.
    private lazy var endTimer = PlayEndTimer { [weak self] in self?.stopIfAtEnd() }

    /// The bundled house reels (Contents/Resources/productions), sorted by title. Not in the reel list or on the shelf
    /// since P3 (D-0048); Help ▸ Credits still credits them, as the Catalogue window shows their drawings.
    static func houseReels() -> [URL] {
        (Bundle.main.urls(forResourcesWithExtension: "reel", subdirectory: "productions") ?? [])
            .sorted { StageRunner.field("title", path: $0.path) < StageRunner.field("title", path: $1.path) }
    }

    init() {
        #if DEBUG
        // `--reading-speed slower|standard|faster` plays at that reading speed for this run, without saving it (RT1's deck)
        if let i = CommandLine.arguments.firstIndex(of: "--reading-speed"), CommandLine.arguments.count > i + 1,
           let r = ReadingSpeed(rawValue: CommandLine.arguments[i + 1]) { readingSpeed = r }
        // `--step-through` turns step-through reading on for this run, without saving it (SP1's deck)
        if CommandLine.arguments.contains("--step-through") { stepThrough = true }
        // `--no-step-through` turns it off for this run, without saving it (ST1's deck)
        if CommandLine.arguments.contains("--no-step-through") { stepThrough = false }
        #endif
        var list: [ReelEntry] = []
        if let url = Bundle.main.url(forResource: "the-cabin-on-the-cliff", withExtension: "reel") {
            list.append(ReelEntry(path: url.path, section: .bundled))
        }
        // every other reel in the bundle is an example, sorted by its title
        let examples = (Bundle.main.urls(forResourcesWithExtension: "reel", subdirectory: nil) ?? [])
            .filter { $0.lastPathComponent != "the-cabin-on-the-cliff.reel" }
            .sorted { StageRunner.field("title", path: $0.path) < StageRunner.field("title", path: $1.path) }
        for url in examples {
            list.append(ReelEntry(path: url.path, section: .examples))
        }
        // the packs: the starter set's (P3, D-0048, under House style; the other house reels left the list) and those added
        // to the library (G1, under Added), each by its first length, so the last one played can be found again
        // the house reels kept as a showcase (House stock, owner, P3), under House style too
        let resources = Bundle.main.resourceURL
        for url in Library.bundledReels where url.deletingLastPathComponent().lastPathComponent == "productions"
            && url.deletingLastPathComponent().deletingLastPathComponent() == resources {
            list.append(ReelEntry(path: url.path, section: .house))
        }
        let added = ReelShelf.load(bundledReels: [], bundledPacks: Library.bundledPacks, storeRoot: Library.storeRoot)
        for item in added.filter({ $0.kind == .bundled }) + added.filter({ $0.kind == .added }) {
            if let first = item.choices.first { list.append(ReelEntry(added: item, first)) }
        }
        #if DEBUG
        debugLog("reel list: \(list.count) reels (bundled \(list.filter { $0.section == .bundled }.count), examples \(list.filter { $0.section == .examples }.count))")
        #endif
        #if DEBUG
        if let i = CommandLine.arguments.firstIndex(of: "--reel"), CommandLine.arguments.count > i + 1 {
            list.append(ReelEntry(path: CommandLine.arguments[i + 1], section: .test))
        }
        #endif
        // Opened files from last time: found by their bookmark, or listed as missing.
        for r in Remembered.records() {
            var stale = false
            if let url = try? URL(resolvingBookmarkData: r.bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale),
               FileManager.default.fileExists(atPath: url.path) {
                list.append(ReelEntry(path: url.standardizedFileURL.path, section: .opened, recordID: r.id, bookmark: (try? url.bookmarkData())))
                debugLog("start: opened file found: \(url.lastPathComponent)\(stale ? " (bookmark refreshed)" : "")")
            } else {
                list.append(ReelEntry(missingName: r.name, path: r.path, recordID: r.id, bookmark: r.bookmark))
                debugLog("start: opened file missing: \(r.name)")
            }
        }
        entries = list
        // Start where the owner left off. A missing or unknown last reel opens the bundled reel, with no alert.
        let saved = UserDefaults.standard.string(forKey: Remembered.lastReelKey)
        // another length of an added reel (G2) isn't in the list; it is opened as the shelf would open it
        let last = saved.flatMap { key in list.first(where: { $0.savedKey == key && !$0.missing })
            ?? ReelShelf.find(key: key, in: added).map { ReelEntry(added: $0.item, $0.length) } }
        let bundled = list.first(where: { $0.bundled })
        if let l = last, open(l, "start", persist: false) {
            restorePosition()                              // paused, at the saved time, shot and (if kept) speed
        } else {
            // a first launch, or a last reel that is gone or no longer reads (which has set its message)
            if let b = bundled {
                open(b, "start", persist: false)
            } else {
                error = "The bundled staging file is missing."
            }
            clock.play(at: Date())
            sync()
        }
        refreshRecents()
        saveOpenedRecords()
        #if DEBUG
        // the Debug checks drive the player itself, so they start there (`--player` does too)
        if ["--selftest", "--ax-dump", "--player"].contains(where: CommandLine.arguments.contains) { onShelf = false }
        // `--reel <file> --reel-at S` opens that reel in the player, paused S seconds into it, for window shots (D1)
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--reel-at"), args.count > i + 1, let s = Double(args[i + 1]), s.isFinite,
           let e = list.last(where: { $0.section == .test }), open(e, "reel-at", persist: false) {
            seek(to: s, "reel-at")
            onShelf = false
            // `--reel-play` then presses Play, as a person would (HT2's end-of-reel check)
            if args.contains("--reel-play") { togglePlay("reel-play") }
            // `--reel-hold N`, with `--step-through`: plays the last moment up to the reel's Nth words and holds there;
            // `--reel-back` then presses Last Words a second later (ST1's deck)
            if let j = args.firstIndex(of: "--reel-hold"), args.count > j + 1, let n = Int(args[j + 1]), stepThrough,
               holds.times.indices.contains(n - 1) {
                seek(to: max(holds.start(ofWords: n - 1), holds.times[n - 1] - 0.3), "reel-hold")
                if !playing { togglePlay("reel-hold") }
                if args.contains("--reel-back") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.back("reel-back") }
                }
            }
            // `--shot-after S --window-shot <png>`: the whole window, its title bar and toolbar too, S seconds in, then
            // quit (ST1's deck)
            if let j = args.firstIndex(of: "--shot-after"), args.count > j + 1, let s = Double(args[j + 1]), s.isFinite,
               let k = args.firstIndex(of: "--window-shot"), args.count > k + 1 {
                DispatchQueue.main.asyncAfter(deadline: .now() + s) { [weak self] in
                    if let frame = self?.window?.contentView?.superview,
                       let rep = frame.bitmapImageRepForCachingDisplay(in: frame.bounds) {
                        frame.cacheDisplay(in: frame.bounds, to: rep)
                        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: args[k + 1]))
                    }
                    exit(0)
                }
            }
        }
        #endif
    }

    /// The saved time, shot and speed, applied after a reel is opened. The film starts paused.
    private func restorePosition() {
        let t = UserDefaults.standard.double(forKey: Remembered.timeKey)
        clock = PlayClock(total: timeline.total, at: t, speed: speed)
        switch UserDefaults.standard.string(forKey: Remembered.shotKey) {
        case "wide": shot = .wide
        case "middle": shot = .middle
        case "close": shot = .close
        default: shot = nil
        }
        if Remembered.keepSpeed {
            let s = UserDefaults.standard.double(forKey: Remembered.speedKey)
            if [0.5, 1, 2, 4].contains(s) { speed = s }
        }
        clock.setSpeed(speed, at: Date())
        sync()
        debugLog("start: restored \(fmt(clock.base)), paused, shot \(shot.map { "\($0)" } ?? "scene's own"), speed \(speed)x")
    }

    /// Saves the open file list (bookmarks, so a moved file still resolves). Missing entries keep their old bookmark.
    func saveOpenedRecords() {
        let recs: [Remembered.Record] = entries.filter { $0.section == .opened }.compactMap { e in
            guard let rid = e.recordID, let bm = e.bookmark else { return nil }
            return Remembered.Record(id: rid, name: (e.path as NSString).lastPathComponent, path: e.path, bookmark: bm)
        }
        Remembered.saveRecords(recs)
    }

    /// Saves where the owner is: the reel, the time, the shot and (for the setting) the speed.
    func persistPosition() {
        if let key = current?.savedKey { Remembered.set(key, Remembered.lastReelKey) }
        Remembered.set(clock.time(at: Date()), Remembered.timeKey)
        Remembered.set(shot.map { "\($0)" }, Remembered.shotKey)
        Remembered.set(speed, Remembered.speedKey)
    }

    /// The library's added reels changed (G1): the Added section follows. An added reel that was removed while open
    /// gives way to the bundled reel, as a removed opened file does.
    private var addedLengths: [String] = []
    /// The packs the app ships with, read once.
    static let starterPacks = ReelShelf.bundledPacks(Library.bundledPacks)
    func setAdded(_ items: [ShelfItem]) {
        let fresh = items.compactMap { i in i.choices.first.map { ReelEntry(added: i, $0) } }
        let old = entries.filter { $0.section == .added }
        // every length's key and path, not only the listed first ones: a pack updated without the length on screen counts
        let lengths = items.flatMap { i in i.choices.map { ReelShelf.playKey(i, $0) + "|" + $0.reel.standardizedFileURL.path } }
        guard old.map(\.id) != fresh.map(\.id) || old.map(\.path) != fresh.map(\.path)
                || old.map(\.title) != fresh.map(\.title) || lengths != addedLengths else { return }
        addedLengths = lengths
        // the reel on screen may be any of a pack's lengths (G2): it gives way only when its pack no longer has it
        let wasOnScreen = current?.section == .added && !items.contains { i in
            i.choices.contains { ReelShelf.playKey(i, $0) == current?.id && $0.reel.standardizedFileURL.path == current?.path }
        }
        // the bundled packs (P3, D-0048) under House style, except one an added copy with a higher version stands for;
        // rebuilt each time, so a bundled pack comes back when that added copy is removed
        let starter = Self.starterPacks.filter { b in !items.contains { $0.id == b.id } }
            .compactMap { i in i.choices.first.map { ReelEntry(added: i, $0) } }
        entries.removeAll { e in e.section == .added || (e.section == .house && (e.recordID?.hasPrefix("pack:") ?? false)) }
        let atHouse = entries.firstIndex { $0.section.rawValue > ReelSection.house.rawValue } ?? entries.count
        entries.insert(contentsOf: starter, at: atHouse)
        let at = entries.firstIndex { $0.section.rawValue > ReelSection.added.rawValue } ?? entries.count
        entries.insert(contentsOf: fresh, at: at)
        if wasOnScreen, let b = entries.first(where: { $0.bundled }) { open(b, "library") }
    }

    /// A reel chosen on the shelf (G1), in the length chosen (G2; a reel's only length otherwise): it opens and plays
    /// from the start. The length already open in the player (the last one, restored at launch, or the one just left)
    /// picks up where it was instead, as a book does. False, with the message set, if it won't open; the reel on
    /// screen stays.
    @discardableResult
    func play(_ item: ShelfItem, _ length: ShelfLength? = nil) -> Bool {
        guard let length = length ?? item.choices.first else { return false }
        let path = length.reel.standardizedFileURL.path
        if let c = current, c.path == path, !c.missing, error == nil, timeline.count > 0 {
            if !playing { togglePlay("library") }          // at the end, Play starts again from 0
            debugLog("library: resume \"\(c.title)\" at \(fmt(clock.time(at: Date())))")
            return true
        }
        let entry = entries.first { $0.path == path && !$0.missing && $0.section != .test && $0.section != .opened }
            ?? (item.packID != nil ? ReelEntry(added: item, length) : ReelEntry(path: path, section: .house))
        guard open(entry, "library") else { return false }
        togglePlay("library")
        return true
    }

    func refreshRecents() {
        recents = NSDocumentController.shared.recentDocumentURLs
    }

    /// Opens a staging file the owner chose (Open, Open Recent, drag and drop, the Dock icon). A file already listed is
    /// selected, not listed twice. A file that will not read shows a message and leaves the current reel as it is.
    func openFile(_ url: URL, _ source: String) {
        let path = url.standardizedFileURL.path
        if let existing = entries.first(where: { $0.path == path && !$0.missing }) {
            guard open(existing, source) else { return }     // it has set its message; the current reel stays
            if !existing.appOwned, !Remembered.isolated { NSDocumentController.shared.noteNewRecentDocumentURL(url) }   // the app's own reels are not "recent"
            refreshRecents()
            return
        }
        do {
            _ = try StageRunner.open(path)                 // reads and checks the file; a failure changes nothing
        } catch {
            report(error, path: path, source)
            return
        }
        // A missing entry at this path is replaced by the file found there, keeping its place in the list.
        let old = entries.first(where: { $0.path == path && $0.missing })
        let rid = old?.recordID ?? UUID().uuidString
        entries.removeAll { $0.path == path && $0.missing }
        let entry = ReelEntry(path: path, section: .opened, recordID: rid, bookmark: (try? url.bookmarkData()))
        entries.append(entry)
        saveOpenedRecords()
        open(entry, source)
        if !Remembered.isolated { NSDocumentController.shared.noteNewRecentDocumentURL(url) }   // AC1: not in an isolated run
        refreshRecents()
        message = nil                                       // a good open clears an earlier message that is still waiting
    }

    /// Removes one opened file from the list. If it was the reel on screen, the bundled reel opens instead.
    func removeOpened(_ e: ReelEntry) {
        guard e.section == .opened else { return }
        let wasOnScreen = current?.id == e.id
        entries.removeAll { $0.id == e.id }
        saveOpenedRecords()
        debugLog("list: removed \(e.title)")
        if wasOnScreen, let b = entries.first(where: { $0.bundled }) { open(b, "list") }
    }

    /// File ▸ Clear Opened List: every opened file leaves the list and Open Recent. The bundled reel stays.
    func clearOpened(_ source: String) {
        let wasOpened = current?.section == .opened
        entries.removeAll { $0.section == .opened }
        saveOpenedRecords()
        NSDocumentController.shared.clearRecentDocuments(nil)
        refreshRecents()
        debugLog("\(source): cleared the opened list")
        if wasOpened, let b = entries.first(where: { $0.bundled }) { open(b, source) }
    }

    #if DEBUG
    /// Debug only: a clean start. Removes every "staged." key, clears the list, and opens the bundled reel. Saving
    /// stays off for the rest of this run, so the reset is what `defaults read` shows afterwards.
    func resetAllState() {
        Remembered.resetAll()
        entries.removeAll { $0.section == .opened }
        NSDocumentController.shared.clearRecentDocuments(nil)
        refreshRecents()
        if let b = entries.first(where: { $0.bundled }) { open(b, "reset", persist: false) }
        shot = nil
        debugLog("reset: staged state removed")
    }
    #endif

    /// Opens a reel from the library. Everything resets: time, scene, shot and playing (paused). Speed resets to 1× unless
    /// the setting keeps it. The previous reel stays on screen if the new one cannot be read.
    /// Returns false, with a message set, when the file will not read.
    @discardableResult
    func open(_ e: ReelEntry, _ source: String, persist: Bool = true) -> Bool {
        var ids: [String] = []
        do { ids = try StageRunner.open(e.path) } catch {
            report(error, path: e.path, source)
            return false
        }
        let keep = Remembered.keepSpeed
        names = ids
        titles = ids.indices.map { StageRunner.title(sceneIndex: $0) }
        timeline = StageRunner.timeline(speed: readingSpeed)   // at Standard, each scene's own length (at least 1 s)
        holds = StageRunner.stepHolds(speed: readingSpeed)
        if held { held = false }
        error = nil
        // read the title and credit again: the file may have changed since it was listed
        let fresh = ReelEntry(path: e.path, section: e.section, recordID: e.recordID, bookmark: e.bookmark, heading: e.heading)
        if let i = entries.firstIndex(where: { $0.id == e.id }) { entries[i] = fresh }
        current = fresh
        shot = nil
        if !keep { speed = 1 }
        clock = PlayClock(total: timeline.total, at: 0, speed: speed)   // paused at the start
        sync()
        debugLog("\(source): open \"\(e.title)\" with \(ids.count) scenes, \(fmt(timeline.total)); speed \(speed)x (keep speed \(keep)); reading \(readingSpeed.rawValue)")
        if persist { persistPosition() }                     // at launch the saved position is read first, then restored
        return true
    }

    /// The alert for a file that will not read.
    private func report(_ error: Error, path: String, _ source: String) {
        let problem = (error as? StageRunnerError)?.message ?? "\(error)"
        let name = (path as NSString).lastPathComponent
        message = "\(name) could not be opened: \(problem)."
        debugLog("\(source): \(name) could not be opened: \(problem)")
    }

    /// The position on the film at a date: the clock at the chosen speed, never past the end. Asking changes nothing
    /// (it is asked while SwiftUI draws); a clock found at the end is stopped just after, as `sync()`'s stop would.
    func now(_ date: Date) -> Double {
        if clock.reachedEnd(at: date) { DispatchQueue.main.async { [weak self] in self?.stopIfAtEnd() } }
        let t = clock.time(at: date)
        // step-through (SP1): a running clock never reads past the hold it is heading for; the hold's stop is just after
        if stepThrough, clock.playing, let h = pendingHold, t >= h {
            DispatchQueue.main.async { [weak self] in self?.stopAtHold() }
            return h
        }
        return t
    }

    /// Publishes whether the clock runs, and sets the stop at the reel's end (HT2): due when the clock reaches the
    /// end, so the player stops there, holds the last frame and shows Play, whether or not anything asks for the time.
    private func sync() {
        if playing != clock.playing { playing = clock.playing }
        endTimer.set(clock)
        // step-through (SP1): the stop at the next hold ahead; with the mode off, or the clock stopped, there is none
        pendingHold = stepThrough && clock.playing ? holds.next(after: clock.time(at: Date())) : nil
        if let h = pendingHold {
            var toHold = clock
            toHold.total = h
            holdTimer.set(toHold)
        } else {
            holdTimer.cancel()
        }
    }

    /// The stop at a hold (SP1): if the clock has reached the hold it was heading for, it stops exactly there and
    /// waits; if it hasn't yet, the stop is set again. VoiceOver hears the words held, then how to go on.
    private func stopAtHold() {
        guard stepThrough, clock.playing, let h = pendingHold else { return }
        let date = Date()
        guard clock.time(at: date) >= h else { sync(); return }
        clock.pause(at: date)
        clock.seek(to: h, at: date)
        held = true
        sync()
        debugLog("step-through: hold at \(fmt(h))")
        let words = StageRunner.words(atReelTime: h, speed: readingSpeed).joined(separator: " ")
        let say = (words.isEmpty ? "" : words + " ") + "Space for the next words."
        NSAccessibility.post(element: window ?? NSApp as Any, notification: .announcementRequested,
                             userInfo: [.announcement: say, .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }

    /// Space, a click on the picture, or Playback ▸ Next Words, with step-through on (SP1): at a hold, play on; while
    /// a line is still within its time, go to its hold and play on from there; otherwise play or pause as before.
    func press(_ source: String = "key") {
        guard stepThrough else { togglePlay(source); return }
        catchHold()
        let t = now(Date())
        switch holds.press(at: t, held: held, playing: clock.playing) {
        case .moveOn:
            debugLog("\(source): next words from \(fmt(t))")
            togglePlay(source)
        case .jump(let h):
            debugLog("\(source): next words early, from \(fmt(t)) to \(fmt(h))")
            clock.seek(to: h, at: Date())
            sync()
            persistPosition()
        case .playPause:
            togglePlay(source)
        }
    }

    /// ⇧Space, Last Words or the reading bar's ‹ button, with step-through on (ST1, D-0095): plays the previous words
    /// again from their start, and holds at their end as before. Crosses into the previous scene; at the reel's first
    /// words it plays them again; before any words have started it does nothing.
    func back(_ source: String = "key") {
        guard stepThrough else { return }
        catchHold()
        let t = now(Date())
        guard let s = holds.back(at: t) else { debugLog("\(source): last words from \(fmt(t)): none"); return }
        if held { held = false }
        let date = Date()
        clock.seek(to: s, at: date)
        _ = clock.play(at: date)
        sync()
        debugLog("\(source): last words, from \(fmt(t)) to \(fmt(s))")
        persistPosition()
    }

    /// The reading bar at reel time t (ST1), or nil with step-through off.
    func readingBar(at t: Double) -> ReadingBar? {
        ReadingBar.state(stepThrough: stepThrough, holds: holds, at: t, held: held, playing: playing, total: timeline.total)
    }

    /// A hold the running clock has already reached, whose stop hasn't run yet (timer jitter), is taken now, so a
    /// press or a speed change in those milliseconds acts on the hold instead of passing it (SP1).
    private func catchHold() {
        if stepThrough, clock.playing, let h = pendingHold, clock.time(at: Date()) >= h { stopAtHold() }
    }

    /// Turns step-through reading on or off (SP1). Off drops a hold where it is, paused; on holds at the next line's end.
    func setStepThrough(_ on: Bool, _ source: String = "menu") {
        guard on != stepThrough else { return }
        stepThrough = on
        if !Remembered.muted { UserDefaults.standard.set(on, forKey: Remembered.stepThroughKey) }
        held = false
        sync()
        debugLog("\(source): step-through \(on ? "on" : "off")")
    }

    /// The stop at the end: if the clock is there, it stops at the reel's length; if it isn't yet, the stop is set again.
    private func stopIfAtEnd() {
        guard clock.playing else { return }
        // step-through (SP1): a hold just before the end comes first, even when both stops are due together
        if stepThrough, let h = pendingHold, h < clock.total { stopAtHold(); return }
        guard clock.reachedEnd(at: Date()) else { sync(); return }
        clock.stopAtEnd()
        sync()
        debugLog("clock reached the end at \(fmt(timeline.total)); stopped")
    }

    func togglePlay(_ source: String = "button") {
        if held { held = false }                              // at a hold (SP1), Play moves on
        if playing {
            clock.pause(at: Date())
            debugLog("\(source): pause at \(fmt(clock.base))")
        } else {
            if clock.play(at: Date()) {
                debugLog("\(source): play at the end; restart from 0")   // deliberate: play at the end starts the film again
            }
            debugLog("\(source): play from \(fmt(clock.base)) at \(speed)x")
        }
        sync()
        persistPosition()
    }

    func setSpeed(_ s: Double, _ source: String = "button") {
        catchHold()
        let before = clock.time(at: Date())
        clock.setSpeed(s, at: Date())
        speed = s
        sync()
        debugLog("\(source): speed \(s)x at \(fmt(before))")
        persistPosition()
    }

    /// Sets the reading speed. The picture stays where it is (the same scene, at the same moment of it); the scrub
    /// bar and the time show the reel's length at the new speed; playing or paused stays as it was.
    func setReadingSpeed(_ r: ReadingSpeed, _ source: String = "menu") {
        guard r != readingSpeed else { return }
        let date = Date(), wasPlaying = clock.playing
        let before = clock.time(at: date)
        var after = current == nil || timeline.count == 0 ? 0 : StageRunner.reelTime(before, from: readingSpeed, to: r)
        readingSpeed = r
        Remembered.set(r.rawValue, Remembered.readingSpeedKey)   // muted runs keep it for this run only (AC1)
        if current != nil, timeline.count > 0 {
            timeline = StageRunner.timeline(speed: r)
            holds = StageRunner.stepHolds(speed: r)
            // a hold stays a hold: the same line's end at the new speed, taken exactly from the new holds
            if held {
                if let h = holds.times.min(by: { abs($0 - after) < abs($1 - after) }), abs(h - after) < 1e-3 { after = h } else { held = false }
            }
            clock = PlayClock(total: timeline.total, at: after, speed: speed)
            // a playing reel goes on playing, unless it had reached the end: then it stays stopped there (play would
            // start it again from 0)
            if wasPlaying && after < timeline.total { _ = clock.play(at: date) }
        }
        sync()
        debugLog("\(source): reading speed \(r.rawValue) at \(fmt(before)), now \(fmt(after)) of \(fmt(timeline.total))")
        persistPosition()
    }

    func seek(to t: Double, _ source: String = "scrub") {
        // a scrub drops a hold (SP1) and goes on as before it, playing
        let wasHeld = held
        if held { held = false }
        clock.seek(to: t, at: Date())
        // (a scrub to the very end stays stopped there: play at the end would start the reel again from 0)
        if wasHeld && clock.base < clock.total { clock.play(at: Date()) }
        sync()
        debugLog("\(source): seek to \(fmt(clock.base))")
        persistPosition()
    }

    /// Jumps to the start of the scene `n` places away from the one playing now (clamped to the film).
    func step(by n: Int, _ source: String = "button") {
        let here = timeline.index(at: now(Date()))
        let target = min(max(0, here + n), max(0, timeline.count - 1))
        seek(to: timeline.start(of: target), source)
        debugLog("\(source): scene \(here + 1) to scene \(target + 1)")
    }

    func select(scene i: Int, _ source: String = "button") {
        seek(to: timeline.start(of: i), source)
        debugLog("\(source): selected scene \(i + 1)")
    }

    func setShot(_ s: StageShot?, _ source: String = "button") {
        shot = s
        debugLog("\(source): shot \(s.map { "\($0)" } ?? "scene's own")")
        persistPosition()
    }

    /// The frame at the film time t: the scene playing there, drawn at the shot in effect. A house reel is drawn at
    /// the picture box's own pixel width (D-0047); a staging/1 reel ignores the width. Frames are drawn one at a time,
    /// as the player always has, and none is kept.
    func frame(at t: Double) -> (image: CGImage?, scene: Int) {
        guard timeline.count > 0 else { return (nil, 0) }
        let i = timeline.index(at: t)
        // the reading speed's warp: the player's time into the scene, as the scene's own time (at Standard, the same)
        let local = StageRunner.sceneTime(sceneIndex: i, shown: timeline.localTime(at: t), speed: readingSpeed)
        return (StageRunner.image(sceneIndex: i, t: local, shot: shot, clock: t,
                                  width: drawWidth.map { CGFloat($0) }), i)
    }

    /// The pixel width house frames are drawn at: the picture box times the backing scale (D-0047). Nil until the
    /// window has laid out, so the engine's 1280 is used. Changes settle for 0.2 s first, so a live resize doesn't
    /// draw a frame at every size it passes through; meanwhile the last frame is scaled.
    @Published private(set) var drawWidth: Int? = nil
    private var pendingWidth: DispatchWorkItem?
    func requestDrawWidth(_ w: Int?) {
        // a few pixels either way is the same box (a frame's height rounds to whole pixels, which moves its shape a
        // hair); without this a height-limited box could ask for a new width after every frame it draws
        if let w, let d = drawWidth, abs(w - d) <= 8 { pendingWidth?.cancel(); return }
        guard w != drawWidth else { pendingWidth?.cancel(); return }
        pendingWidth?.cancel()
        let job = DispatchWorkItem { [weak self] in
            guard let self, self.drawWidth != w else { return }
            self.drawWidth = w
            debugLog("picture: draw house frames \(w.map(String.init) ?? "at 1280") px wide")
        }
        pendingWidth = job
        DispatchQueue.main.asyncAfter(deadline: .now() + (drawWidth == nil ? 0 : 0.2), execute: job)
    }

    /// The scene's title as shown on screen. A scene with no title is "Scene N"; the internal id is never shown.
    func label(_ i: Int) -> String {
        guard titles.indices.contains(i) else { return "" }
        return titles[i].isEmpty ? "Scene \(i + 1)" : titles[i]
    }

    /// "Scene 3, The boot dinner": the name VoiceOver reads for a scene.
    func accessibleName(_ i: Int) -> String {
        guard titles.indices.contains(i) else { return "" }
        return titles[i].isEmpty ? "Scene \(i + 1)" : "Scene \(i + 1), \(titles[i])"
    }

    private func fmt(_ t: Double) -> String { String(format: "%.2f s", t) }
}

/// Reports the window a view is in, as soon as it is in one.
final class WindowWatcher: NSView {
    var found: ((NSWindow) -> Void)?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // after this layout pass, so a restored frame is not overwritten by the window's first sizing
        if let w = window { DispatchQueue.main.async { [weak self] in self?.found?(w) } }
    }
}

/// The window's frame, kept under "staged.windowFrame" and restored at launch if it is still on a screen. It also tells
/// the player which window is its own, and whether that window is the key window.
struct WindowFrameKeeper: NSViewRepresentable {
    final class Box {
        var window: NSWindow?
        var observers: [NSObjectProtocol] = []

        func attach(_ w: NSWindow) {
            player.window = w
            player.windowIsKey = w.isKeyWindow
            guard window !== w else { return }
            window = w
            observers.forEach { NotificationCenter.default.removeObserver($0) }
            if let s = UserDefaults.standard.string(forKey: Remembered.frameKey) {
                let r = NSRectFromString(s)
                if r.width > 300, r.height > 300, NSScreen.screens.contains(where: { $0.visibleFrame.intersects(r) }) {
                    w.setFrame(r, display: true)
                }
            }
            let save: (Notification) -> Void = { [weak w] _ in
                if let w { Remembered.set(NSStringFromRect(w.frame), Remembered.frameKey) }
            }
            let center = NotificationCenter.default
            observers = [
                center.addObserver(forName: NSWindow.didMoveNotification, object: w, queue: .main, using: save),
                center.addObserver(forName: NSWindow.didEndLiveResizeNotification, object: w, queue: .main, using: save),
                center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: w, queue: .main) { _ in player.windowIsKey = true },
                center.addObserver(forName: NSWindow.didResignKeyNotification, object: w, queue: .main) { _ in player.windowIsKey = false },
            ]
        }
    }

    func makeCoordinator() -> Box { Box() }

    func makeNSView(context: Context) -> WindowWatcher {
        let view = WindowWatcher()
        let box = context.coordinator
        view.found = { box.attach($0) }
        return view
    }

    func updateNSView(_ nsView: WindowWatcher, context: Context) {}
}

struct PlayerView: View {
    @Environment(\.displayScale) private var displayScale
    @ObservedObject var player: Player
    @AppStorage(Remembered.sidebarKey) private var savedSidebarWidth: Double = 220
    @State private var sessionSidebarWidth: Double? = nil      // set only in a muted run (AC1): not saved
    @State private var dragStart: Double? = nil

    private var sidebarWidth: Double { sessionSidebarWidth ?? savedSidebarWidth }
    private func setSidebarWidth(_ w: Double) {
        if Remembered.muted { sessionSidebarWidth = w } else { savedSidebarWidth = w }
    }

    /// The line between the sidebar and the picture. Dragging it changes the sidebar's width, kept for the next launch.
    private var sidebarDivider: some View {
        Rectangle()
            .fill(Color(nsColor: .separatorColor))
            .frame(width: 1)
            .padding(.horizontal, 2)
            .contentShape(Rectangle().inset(by: -3))
            .onHover { inside in if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() } }
            .gesture(
                DragGesture()
                    .onChanged { v in
                        let start = dragStart ?? sidebarWidth
                        dragStart = start
                        setSidebarWidth(min(max(start + v.translation.width, 180), 380))
                    }
                    .onEnded { _ in dragStart = nil }
            )
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 12, paused: !player.playing)) { tl in
            let t = player.now(tl.date)
            let frame = player.frame(at: t)
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    library()
                    Divider()
                    sceneList(current: frame.scene)
                }
                .frame(width: sidebarWidth)
                sidebarDivider
                Divider()
                VStack(spacing: 12) {
                    picture(frame.image, scene: frame.scene)
                    caption(frame.scene)
                    transport(t)
                }
                .padding(16)
            }
        }
        .frame(minWidth: 860, minHeight: 640)
        .navigationTitle(player.current?.title ?? "Staged")
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in handleDrop(providers, player) }
    }

    /// The reel's title and credit, then the library: Bundled reels, and a Test section in Debug builds only.
    private func library() -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let c = player.current {
                Text(c.title)
                    .font(.headline)
                    .lineLimit(2)
                    .accessibilityIdentifier("reel.title")
                if !c.credit.isEmpty {
                    Text(c.credit)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("reel.credit")
                }
                // a drawing that carries its story's licence shows it with the reel (house reels, D-0035)
                ForEach(StageRunner.licences, id: \.self) { licence in
                    Text("Drawings: \(licence)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("reel.licence")
                }
            }
            List {
                // Test entries exist only in DEBUG builds (see Player.init), so Release shows Bundled and Opened only.
                ForEach(ReelSection.allCases, id: \.self) { section in
                    if player.entries.contains(where: { $0.section == section }) {
                        Section(section.heading) {
                            ForEach(player.entries.filter { $0.section == section }) { reelRow($0) }
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            .frame(height: libraryHeight)
        }
        .padding(10)
    }

    /// The library is only as tall as its rows and headings, so the reel list and the scene list read as one sidebar.
    private var libraryHeight: CGFloat {
        let sections = Set(player.entries.map { $0.section }).count
        let rows = CGFloat(player.entries.count) * 42 + CGFloat(sections) * 34 + 16
        return min(rows, 330)                                // more reels than fit: the list scrolls
    }

    private func reelRow(_ e: ReelEntry) -> some View {
        let chosen = player.current?.id == e.id
        return Button { if !e.missing { player.open(e, "list") } } label: {    // a file that cannot be found is greyed, not chosen
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(e.title)
                        .font(.system(size: 13, weight: chosen ? .bold : .regular))
                        .foregroundStyle(e.missing ? Color.secondary : Color.primary)
                        .lineLimit(1)
                    if e.section == .opened {                // the file name tells two copies of one reel apart
                        Text((e.path as NSString).lastPathComponent)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, 3)
        .padding(.horizontal, 6)
        .background(chosen ? Color.accentColor.opacity(0.25) : Color.clear)
        .cornerRadius(5)
        .accessibilityLabel("Reel, \(e.title)")
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .accessibilityIdentifier("reel.\(e.section == .bundled ? "bundled" : e.section == .examples ? "example" : e.section == .house ? "house" : e.section == .added ? "added" : e.section == .test ? "test" : "opened")")
        .help(e.missing ? "This file was not found. Remove it from the list." : e.title)
        .contextMenu {
            if e.section == .opened {
                Button("Remove from Opened List") { player.removeOpened(e) }
            }
        }
    }

    private func sceneList(current: Int) -> some View {
        List {
            ForEach(player.names.indices, id: \.self) { i in
                Button {
                    player.select(scene: i, "list")
                } label: {
                    HStack {
                        Text("\(i + 1). \(player.label(i))")
                            .font(.system(size: 14, weight: i == current ? .bold : .regular))
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.vertical, 4)
                .padding(.horizontal, 6)
                .background(i == current ? Color.accentColor.opacity(0.25) : Color.clear)
                .cornerRadius(5)
                .accessibilityLabel(player.accessibleName(i))
                .accessibilityAddTraits(i == current ? .isSelected : [])
                .accessibilityIdentifier("scene.\(i + 1)")
                .help(player.label(i))
            }
        }
        .listStyle(.sidebar)
    }

    /// The scene fills the free space at its own shape (D-0047): a staging/1 reel's 4:3, a house frame's own (Plan 9's
    /// rooms are about 1.7:1), never stretched. Nothing else is drawn over it. A house reel is asked for frames as wide
    /// as the box's pixels, so they stay sharp on a Retina screen.
    private func picture(_ img: CGImage?, scene: Int) -> some View {
        GeometryReader { geo in
            let box = PictureFit.box(space: geo.size, image: img.map { CGSize(width: $0.width, height: $0.height) })
            let w = box.width, h = box.height
            let want = StageRunner.isHouse ? PictureFit.renderWidth(boxWidth: w, scale: displayScale, cap: PictureFit.playerCap) : nil
            VStack {
                Spacer(minLength: 0)
                if let img {
                    Image(decorative: img, scale: 1)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: w, height: h)
                        .border(Color.black, width: 2)
                        // nothing is drawn over the picture at a hold: the reading bar under it says so (ST1, D-0095)
                } else {
                    Text(player.error ?? "No frame to show.")
                        .foregroundStyle(.secondary)
                        .frame(width: w, height: h)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear { player.requestDrawWidth(want) }
            .onChange(of: want) { _, new in player.requestDrawWidth(new) }
            // with step-through on (SP1), a click on the picture does what Space does; off, a click does nothing, as before
            .modifier(StepClick(on: player.stepThrough) { player.press("click") })
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(player.held ? "\(player.accessibleName(scene)), waiting" : player.accessibleName(scene))
            .accessibilityIdentifier("picture")
        }
        .frame(minHeight: 300)
    }

    /// The scene's caption, under the picture. The credit line is under the reel title in the sidebar.
    private func caption(_ scene: Int) -> some View {
        Text(player.label(scene))
            .font(.headline)
    }

    private func transport(_ t: Double) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Button { player.step(by: -1, "button") } label: { Text("◀ Previous") }
                    .accessibilityLabel("Previous scene")
                    .accessibilityIdentifier("transport.previous")
                Button { player.togglePlay("button") } label: { Text(player.playing ? "Pause" : "Play").frame(width: 60) }
                    .accessibilityLabel(player.playing ? "Pause" : "Play")
                    .accessibilityIdentifier("transport.play")
                Button { player.step(by: 1, "button") } label: { Text("Next ▶") }
                    .accessibilityLabel("Next scene")
                    .accessibilityIdentifier("transport.next")
                Spacer()
                HStack(spacing: 4) {
                    speedButton(0.5, "0.5×", "speed.0.5x")
                    speedButton(1, "1×", "speed.1x")
                    speedButton(2, "2×", "speed.2x")
                    speedButton(4, "4×", "speed.4x")
                }
                Picker("Shot", selection: Binding(get: { player.shot }, set: { player.setShot($0, "button") })) {
                    Text("Scene's own").tag(StageShot?.none)
                    Text("Wide").tag(StageShot?.some(.wide))
                    Text("Middle").tag(StageShot?.some(.middle))
                    Text("Close").tag(StageShot?.some(.close))
                }
                .frame(width: 170)
                .accessibilityLabel("Shot")
                .accessibilityIdentifier("shot")
            }
            if let bar = player.readingBar(at: t) {
                readingBar(bar)
            } else {
                scrubBar(t)
            }
        }
    }

    /// The reading bar (ST1, D-0095): with step-through on, in the scrub bar's place. ‹ Last Words, the count and what
    /// Space does now, Next Words ›. Turning the mode off brings the scrub bar back.
    private func readingBar(_ bar: ReadingBar) -> some View {
        HStack(spacing: 12) {
            Button { player.back("button") } label: { Text("‹ Last Words") }
                .disabled(!bar.canGoBack)
                .help("Play the last words again (⇧Space)")
                .accessibilityLabel("Last words")
                .accessibilityIdentifier("reading.back")
            Spacer()
            HStack(spacing: 10) {
                Text(bar.count)
                    .font(.headline)
                    .monospacedDigit()
                if !bar.hint.isEmpty {
                    Text(bar.hint)
                        .foregroundStyle(.secondary)
                }
            }
            // VoiceOver reads the count and the hint as one: "Words 7 of 41, Space for the next"
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("reading.count")
            Spacer()
            Button { player.press("button") } label: { Text("Next Words ›") }
                .buttonStyle(.borderedProminent)
                .help("The next words (Space)")
                .accessibilityLabel("Next words")
                .accessibilityIdentifier("reading.next")
        }
        .frame(minHeight: 36)
    }

    /// The scrub bar, the time and the scene ticks: with step-through off.
    private func scrubBar(_ t: Double) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Slider(value: Binding(get: { t }, set: { player.seek(to: $0, "scrub") }), in: 0...max(1, player.timeline.total))
                    .accessibilityLabel("Scrub")
                    .accessibilityValue("\(Int(t)) of \(Int(player.timeline.total)) seconds")
                    .accessibilityIdentifier("transport.scrub")
                Text(String(format: "%3.0f / %.0f s", t, player.timeline.total))
                    .monospacedDigit()
                    .frame(width: 110, alignment: .trailing)
            }
            sceneTicks()
        }
    }

    /// A speed button; the chosen speed is filled and marked selected for VoiceOver.
    private func speedButton(_ s: Double, _ text: String, _ id: String) -> some View {
        let chosen = player.speed == s
        return Button { player.setSpeed(s, "button") } label: {
            Text(text)
                .frame(minWidth: 40)
                .padding(.vertical, 4)
                .background(chosen ? Color.accentColor : Color.secondary.opacity(0.15))
                .foregroundStyle(chosen ? Color.white : Color.primary)
                .cornerRadius(5)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Speed \(text)")
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    /// One tick per scene start (and one at the end), along the scrub bar's length.
    private func sceneTicks() -> some View {
        GeometryReader { geo in
            Canvas { ctx, size in
                let total = max(1, player.timeline.total)
                for s in player.timeline.starts + [player.timeline.total] {
                    let x = CGFloat(s / total) * size.width
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: 0))
                    p.addLine(to: CGPoint(x: x, y: size.height))
                    ctx.stroke(p, with: .color(.secondary), lineWidth: 1)
                }
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

#if DEBUG
/// Debug only: `Staged --ax-dump --log <path>` walks the app's windows through accessibilityChildren(), writes each
/// element's role, identifier, label and value to the event log, and exits. It reads only; it changes no setting.
enum AXDump {
    static func start() { poll(0) }

    /// Waits for the window to exist (up to 20 s), then dumps it once.
    static func poll(_ tries: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            if NSApp.windows.contains(where: { $0.contentView != nil }) || tries >= 40 {
                dump()
            } else {
                poll(tries + 1)
            }
        }
    }

    static func dump() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            debugLog("ax windows: \(NSApp.windows.count)")
            for w in NSApp.windows {
                debugLog("ax window: \(w.title) visible=\(w.isVisible)")
                if let root = w.contentView { walk(root, 1) }
            }
            debugLog("ax dump done")
            exit(0)
        }
    }

    static func walk(_ el: Any, _ depth: Int) {
        guard depth < 60, let a = el as? NSAccessibilityProtocol else { return }
        let role = a.accessibilityRole()?.rawValue ?? "-"
        let id = a.accessibilityIdentifier() ?? ""
        let label = a.accessibilityLabel() ?? "-"
        let value = a.accessibilityValue().map { "\($0)" } ?? "-"
        debugLog("ax \(String(repeating: "  ", count: depth))\(role) id=\(id.isEmpty ? "-" : id) label=\(label) value=\(value)")
        // SwiftUI reports its controls through the navigation-order children; plain children can be empty.
        var kids = a.accessibilityChildren() ?? []
        if kids.isEmpty { kids = a.accessibilityChildrenInNavigationOrder() ?? [] }
        for c in kids { walk(c, depth + 1) }
    }
}

/// Debug only: `Staged --reel <file> --reel-at S --reel-play --end-probe [--log <path>]` (HT2) watches the player run
/// past the reel's end without asking the clock for a time itself: every half second for 8 seconds it logs whether the
/// player is playing, and the Play button's and the time's words as the window shows them (read through
/// accessibility), then exits.
enum EndProbe {
    static func start() {
        var k = 0
        func tick() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                var play = "-", time = "-"
                func find(_ el: Any, _ depth: Int) {
                    guard depth < 60, let a = el as? NSAccessibilityProtocol else { return }
                    if a.accessibilityIdentifier() == "transport.play" { play = a.accessibilityLabel() ?? "-" }
                    if a.accessibilityIdentifier() == "transport.scrub" { time = a.accessibilityValue().map { "\($0)" } ?? "-" }
                    var kids = a.accessibilityChildren() ?? []
                    if kids.isEmpty { kids = a.accessibilityChildrenInNavigationOrder() ?? [] }
                    for c in kids { find(c, depth + 1) }
                }
                for w in NSApp.windows { if let root = w.contentView { find(root, 1) } }
                debugLog("probe \(String(format: "%.1f", Double(k + 1) / 2)) s: playing=\(player.playing) button=\(play) time=\(time) total=\(String(format: "%.2f", player.timeline.total))")
                k += 1
                if k < 16 { tick() } else { shot(); debugLog("probe done"); exit(0) }
            }
        }
        tick()
    }

    /// `--window-shot <png>`: the player's window as it draws itself, saved at the end of the probe.
    static func shot() {
        let a = CommandLine.arguments
        guard let i = a.firstIndex(of: "--window-shot"), a.count > i + 1,
              let view = (player.window ?? NSApp.windows.first { $0.isVisible && $0.contentView != nil })?.contentView,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: a[i + 1]))
        debugLog("probe: window shot \(Int(rep.pixelsWide))x\(Int(rep.pixelsHigh))")
    }
}

/// Debug only: `Staged --selftest [--log <path>]` runs each control's player action in turn, prints the state after each,
/// then runs the pause-at-end-then-Space case five times, and exits. It sends no key events and presses no buttons; the GUI
/// checks do that from outside, through accessibility.
enum SelfTest {
    static func state(_ label: String) {
        let t = player.now(Date())
        let scene = player.timeline.index(at: t) + 1
        let shot = player.shot.map { "\($0)" } ?? "own"
        debugLog("selftest \(label): reel=\(player.current?.title ?? "-") t=\(String(format: "%.2f", t)) scene=\(scene) shot=\(shot) speed=\(player.speed) playing=\(player.playing) keepSpeed=\(Remembered.keepSpeed)")
    }

    static func start() {
        var steps: [(String, () -> Void)] = [
            ("start", {}),
            ("pause", { player.togglePlay("selftest") }),
            ("resume", { player.togglePlay("selftest") }),
            ("next scene", { player.step(by: 1, "selftest") }),
            ("previous scene", { player.step(by: -1, "selftest") }),
            ("speed 0.5", { player.setSpeed(0.5, "selftest") }),
            ("speed 2", { player.setSpeed(2, "selftest") }),
            ("speed 4", { player.setSpeed(4, "selftest") }),
            ("speed 1", { player.setSpeed(1, "selftest") }),
            ("list scene 3", { player.select(scene: 2, "selftest") }),
            ("scrub to 10 s", { player.seek(to: 10, "selftest") }),
            ("shot wide", { player.setShot(.wide, "selftest") }),
            ("shot middle", { player.setShot(.middle, "selftest") }),
            ("shot close", { player.setShot(.close, "selftest") }),
            ("shot own", { player.setShot(nil, "selftest") }),
        ]
        // Switching reels, both ways, with the speed setting off and then on. The run is muted, so the setting changes
        // for this run only (`Remembered.setKeepSpeed`, AC1) and the owner's saved setting is never touched.
        if let bundled = player.entries.first(where: { $0.bundled }), let test = player.entries.first(where: { $0.section == .test }) {
            steps += [
                ("setting off: speed 2, scene 3, close shot", {
                    Remembered.setKeepSpeed(false)
                    player.setSpeed(2, "selftest"); player.select(scene: 2, "selftest"); player.setShot(.close, "selftest")
                }),
                ("setting off: switch to the test reel", { player.open(test, "selftest") }),
                ("setting off: switch back to the bundled reel", { player.open(bundled, "selftest") }),
                ("setting on: speed 2, then switch to the test reel", {
                    Remembered.setKeepSpeed(true)
                    player.setSpeed(2, "selftest"); player.open(test, "selftest")
                }),
                ("setting on: switch back to the bundled reel", { player.open(bundled, "selftest") }),
                ("setting cleared: back to the default (off), speed 1", {
                    Remembered.setKeepSpeed(nil)
                    player.setSpeed(1, "selftest")
                }),
            ]
        } else {
            debugLog("selftest: no test reel given (--reel <path>); reel switching not run")
        }
        // `--selftest --drop <file>`: the same drop handler the window uses, given a file URL as a drop would give it.
        if let i = CommandLine.arguments.firstIndex(of: "--drop"), CommandLine.arguments.count > i + 1 {
            let fileURL = URL(fileURLWithPath: CommandLine.arguments[i + 1])
            steps.append(("drop a file onto the window", {
                _ = handleDrop([NSItemProvider(object: fileURL as NSURL)], player, "selftest")
            }))
        }
        for k in 1...5 {
            steps.append(("end case \(k): seek to the end", {
                player.seek(to: player.timeline.total, "selftest")
                _ = player.now(Date())                      // the clock is at the end; its stop comes on the next turn of the main queue, before the state is read
            }))
            steps.append(("end case \(k): space after the end", { player.togglePlay("selftest") }))
        }
        var i = 0
        func next() {
            guard i < steps.count else {
                debugLog("selftest done")
                exit(0)
            }
            let (label, act) = steps[i]
            i += 1
            act()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { state(label); next() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { next() }
    }
}

/// Debug only (AC3, D-0082): the release checks' driver, in the `SelfTest` style. `--release-check-drive <verb>` runs
/// one scripted check in this app, writes what it saw to the event log as `check:` lines, and exits; the runner
/// (scripts/release-checks.sh) reads those lines. It reads the models the windows show, because an app started from a
/// shell gives no accessibility tree to read (AC1). Its Space is a real key event posted to the app's own queue, so it
/// goes through the player's key monitor as a person's would; its click calls the picture's click handler (see
/// `clickPicture`). The system's panels (open, save) are never shown. Verbs:
///   step-through  with `--reel <f> --reel-at 0` (and `--step-through`, last, for the mode on): presses Space to play,
///                 then at each hold logs the stop and moves on, by Space and by the picture's click in turn, to the end;
///   catalogue     with `--catalogue` (and `--catalogue-select <id>`): logs every group and drawing, the chosen drawing
///                 as the inspector shows it, and each `--release-check-search <words>` through the window's search;
///   library       logs the shelf, the length choice, a note and a sheet once the launch arguments' adds and removes are
///                 done; `--release-check-confirm-remove` then clicks the sheet's Remove, and `--release-check-play
///                 <length>` plays that length from the length choice, as Return would.
///   get-more      with `--get-more-reels` (and `--pack-list`): once the list is in, logs each row as the window writes it,
///                 presses Download on `--release-check-download <id>`, logs each state the row goes through to
///                 Installed, then the shelf (AC5, check 12);
///   maker         with `--maker-new … --maker-save-as <path>`: once the reel is saved there and the check has caught up,
///                 logs the check's summary line and every problem, replaced word and note, and whether the maker's own
///                 list noted the file (AC5, check 13).
/// `--release-check-shot <png>` saves the window it ends on (step-through: at the first stop). `--release-check-speed
/// <x>` plays at that speed. It never runs without `--isolated` (which needs `--store`): it changes a scratch store only.
enum CheckDriver {
    static let args = CommandLine.arguments
    static func value(_ k: String) -> String? { args.firstIndex(of: k).flatMap { args.count > $0 + 1 ? args[$0 + 1] : nil } }
    static func values(_ k: String) -> [String] {
        args.indices.filter { args[$0] == k && args.count > $0 + 1 }.map { args[$0 + 1] }
    }
    static func log(_ s: String) { debugLog("check: " + s) }
    static func finish(_ code: Int32) { log(code == 0 ? "done" : "done, with a failure"); exit(code) }
    static func fail(_ s: String) { log("FAIL " + s); finish(1) }
    /// Runs `then` once `ready` holds (polled every 0.1 s), or fails after `limit` seconds.
    static func when(_ what: String, limit: Double, _ ready: @escaping () -> Bool, then: @escaping () -> Void) {
        let start = Date()
        func poll() {
            if ready() { then(); return }
            if Date().timeIntervalSince(start) > limit {
                log("state: shelf=\(player.onShelf) reel=\(player.current?.title ?? "-") window=\(player.window?.title ?? "none") windows=\(NSApp.windows.map { "\($0.title)/\($0.isVisible)" })")
                fail("timed out after \(Int(limit)) s waiting for \(what)"); return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: poll)
        }
        poll()
    }
    static func one(_ s: String) -> String { s.replacingOccurrences(of: "\n", with: " / ") }

    static func launchIfAsked() {
        guard let verb = value("--release-check-drive") else { return }
        // `--isolated` itself, not `muted` (which --end-probe and --ax-dump also set): it quits at launch without --store
        // (Remembered.isolateWindows, AC1), so the driver only ever changes a scratch store (review, AC3)
        guard Remembered.isolated, args.contains("--store") else {
            debugLog("check: refused: --release-check-drive runs only with --isolated and --store"); exit(2)
        }
        log("start \(verb)")
        switch verb {
        case "step-through": DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { stepThrough() }
        case "catalogue": DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { catalogue() }
        case "library": DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { libraryState() }
        case "get-more": DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { getMore() }
        case "maker": DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { maker() }
        default: debugLog("check: unknown verb \(verb)"); exit(2)
        }
        // a run that hangs ends itself; the runner's own limit is longer
        DispatchQueue.main.asyncAfter(deadline: .now() + 600) { fail("the driver ran for 600 s") }
    }

    // MARK: shots and events

    /// The window as it draws itself, as pixels (EndProbe's shot).
    static func bitmap(_ w: NSWindow) -> NSBitmapImageRep? {
        guard let view = w.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
        view.cacheDisplay(in: view.bounds, to: rep)
        return rep
    }
    static func shot(_ w: NSWindow?) {
        guard let path = value("--release-check-shot"), let w, let rep = bitmap(w),
              let png = rep.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: URL(fileURLWithPath: path))
        log("shot \(rep.pixelsWide)x\(rep.pixelsHigh) of \"\(w.title)\"")
    }
    /// Space, as the keyboard sends it, to the player's window.
    static func space(_ w: NSWindow) {
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            if let e = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                        windowNumber: w.windowNumber, context: nil, characters: " ", charactersIgnoringModifiers: " ",
                                        isARepeat: false, keyCode: 49) { NSApp.postEvent(e, atStart: false) }
        }
    }
    /// A click on the picture: the handler the picture's click calls with the mode on (`StepClick`, SP1). A made-up
    /// mouse event never reached SwiftUI's tap gesture here, posted, sent to the window or to the hosting view: an app
    /// started from a shell is never the active app (macOS keeps the front for the app in use), and a click on an
    /// inactive window only activates it. The real click stays the owner's, once.
    static func clickPicture() { player.press("click") }

    // MARK: step-through

    static func stepThrough() {
        when("the player to open the reel", limit: 30, { !player.onShelf && player.current != nil && player.window != nil }) {
            guard let w = player.window else { return }
            NSApp.activate()
            w.makeKeyAndOrderFront(nil)
            if let s = value("--release-check-speed").flatMap(Double.init), s != 1 { player.setSpeed(s, "check") }
            let total = player.timeline.total
            log("step-through \(player.stepThrough ? "on" : "off") holds=\(player.holds.times.count) total=\(String(format: "%.3f", total)) reel=\(player.current?.title ?? "-")")
            var stops = 0, presses = 0
            // Space plays the reel from its start, paused there (no words are up at 0 before the first card is drawn,
            // or a card is: then the press goes to its hold, as SP1 does)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                space(w)
                log("press \(presses) key (play)")
                var lastStop: Double? = nil, pausedSince: Date? = nil, pressedAt: Date? = nil
                func watch() {
                    let t = player.now(Date())
                    // still held at the same stop 3 s after a press: the press did not reach the player
                    if player.held, let l = lastStop, abs(l - t) <= 1e-6, let p = pressedAt, Date().timeIntervalSince(p) > 3 {
                        fail("press \(presses) (\(presses % 2 == 1 ? "key" : "click")) did not move it on from \(String(format: "%.3f", t))"); return
                    }
                    if player.held, lastStop.map({ abs($0 - t) > 1e-6 }) ?? true {
                        stops += 1
                        lastStop = t
                        pausedSince = nil
                        let words = StageRunner.words(atReelTime: t, speed: player.readingSpeed)
                        log("stop \(stops) at \(String(format: "%.3f", t)) hold=\(player.holds.isHold(t)) words=\(words.count) cue=\(player.held)")
                        if stops == 1 { shot(w) }
                        // move on: Space and a click on the picture in turn
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            presses += 1
                            pressedAt = Date()
                            if presses % 2 == 1 {
                                space(w); log("press \(presses) key")
                            } else {
                                clickPicture(); log("press \(presses) click (the picture's handler)")
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: watch)
                        }
                        return
                    }
                    if !player.playing && !player.held {
                        if t >= total - 0.01 {
                            log("end at \(String(format: "%.3f", t)) of \(String(format: "%.3f", total)) stops=\(stops) presses=\(presses)")
                            if stops == 0 { shot(w) }
                            finish(0)
                            return
                        }
                        // stopped short of the end with no hold: a press that did not move it on
                        if let since = pausedSince { if Date().timeIntervalSince(since) > 3 { fail("paused at \(String(format: "%.3f", t)) with no hold") ; return } }
                        else { pausedSince = Date() }
                    } else if player.playing { pausedSince = nil }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05, execute: watch)
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: watch)
            }
        }
    }

    // MARK: catalogue

    static func catalogue() {
        let m = CatalogueWindow.model
        when("the Catalogue to load", limit: 60, { m.loaded && !m.browser.groups.isEmpty }) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                for g in m.browser.groups {
                    log("group \(g.id) count=\(g.drawings.count) section=\(g.section.title) title=\(g.title)")
                    for d in g.drawings { log("drawing \(g.id) \(d.drawingID) name=\(d.name)") }
                }
                if let d = m.selected {
                    // the inspector's own words: the ID and the kind (CatalogueInspector.kind itself); the size text is
                    // written out here as the inspector writes it, so a change of wording there needs one here too
                    let size = d.size.map { "\(Int($0.width.rounded())) × \(Int($0.height.rounded())) house units" } ?? "-"
                    log("selected id=\(d.drawingID) kind=\(CatalogueInspector(drawing: d).kind(d)) size=\(size) group=\(d.groupID) shown=\(m.shownGroups.contains { $0.drawings.contains { $0.id == d.id } })")
                } else if value("--catalogue-select") != nil {
                    log("selected none")
                }
                let window = NSApp.windows.first { $0.identifier?.rawValue == "catalogue" }
                shot(window)
                for q in values("--release-check-search") {
                    m.query = q
                    let found = m.shownGroups.flatMap(\.drawings)
                    log("search \"\(q)\" found=\(found.count)")
                    for d in found { log("found \"\(q)\" \(d.groupID) \(d.drawingID) name=\(d.name)") }
                }
                m.query = ""
                finish(0)
            }
        }
    }

    // MARK: library

    static func dumpLibrary(_ tag: String) {
        log("\(tag)window title=\(player.window?.title ?? "-") shelf=\(player.onShelf)")
        log("\(tag)collection \(library.collection.rawValue) shown=\(library.shown.map(\.id).joined(separator: ","))")
        for i in library.items { log("\(tag)shelf \(i.id) kind=\(i.kind == .added ? "added" : "bundled") title=\(i.title)") }
        if let c = library.choosing {
            for l in c.choices { log("\(tag)length \(c.id) \(l.length) note=\(l.endingNote ?? "No spoilers")") }
        }
        if let n = library.note { log("\(tag)note title=\(one(n.title)) body=\(one(n.body))") }
        if let s = player.window?.attachedSheet {
            for t in texts(s.contentView) { log("\(tag)sheet text=\(one(t))") }
            for b in buttons(s.contentView) { log("\(tag)sheet button=\(b.title) id=\(b.accessibilityIdentifier())") }
        }
    }
    static func texts(_ v: NSView?) -> [String] {
        guard let v else { return [] }
        let mine = (v as? NSTextField).map { [$0.stringValue] } ?? []
        return mine.filter { !$0.isEmpty } + v.subviews.flatMap { texts($0) }
    }
    static func buttons(_ v: NSView?) -> [NSButton] {
        guard let v else { return [] }
        return ((v as? NSButton).map { [$0] } ?? []) + v.subviews.flatMap { buttons($0) }
    }
    /// Quiet: the launch arguments applied, the shelf read, nothing being added or removed, for a whole second.
    static func settled(_ then: @escaping () -> Void) {
        var quietSince: Date? = nil
        when("the library to settle", limit: 90, {
            let quiet = LibraryView.argumentsApplied && library.loaded && library.busy == nil
            if !quiet { quietSince = nil; return false }
            if quietSince == nil { quietSince = Date() }
            return Date().timeIntervalSince(quietSince!) >= 1.0
        }, then: then)
    }

    static func libraryState() {
        settled {
            dumpLibrary("")
            if args.contains("--release-check-confirm-remove") {
                guard let s = player.window?.attachedSheet,
                      let remove = buttons(s.contentView).first(where: { $0.accessibilityIdentifier() == "library.remove.confirm" }) else {
                    fail("no Remove sheet to confirm"); return
                }
                log("click Remove")
                remove.performClick(nil)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    settled { dumpLibrary("after "); shot(player.window); finish(0) }
                }
                return
            }
            if let l = value("--release-check-play") {
                guard let c = library.choosing, c.choices.contains(where: { $0.length == l }) else { fail("no length choice offering \(l)"); return }
                library.picked = l
                library.playPicked()                       // what Return does in the length choice
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    log("played window title=\(player.window?.title ?? "-") shelf=\(player.onShelf) reel=\(player.current?.title ?? "-")")
                    shot(player.window)
                    finish(0)
                }
                return
            }
            shot(player.window)
            finish(0)
        }
    }

    // MARK: get more reels (AC5, check 12)

    static func offerWord(_ o: PackOffer?) -> String {
        switch o {
        case .download?: return "download"
        case .update(let from)?: return "update-from-\(from)"
        case .installed(let v, let bundled)?: return "\(bundled ? "bundled" : "installed")-\(v)"
        case .needsNewer(let v)?: return "needs-\(v)"
        case nil: return "none"
        }
    }
    static func rowWord(_ r: PackListModel.RowState?) -> String {
        switch r ?? .idle {
        case .idle: return "idle"
        case .downloading: return "downloading"
        case .installing: return "installing"
        case .failed(let m): return "failed " + one(m)
        }
    }

    static func getMore() {
        guard let id = value("--release-check-download") else { fail("get-more needs --release-check-download <id>"); return }
        // the window's model is the main actor's; the driver runs on the main queue (as GetMoreReelsWindow's own hooks)
        func listDone() -> Bool { MainActor.assumeIsolated {
            guard let m = GetMoreReelsWindow.model else { return false }
            if case .failed = m.state { return true }
            return m.state == .loaded && m.entries.allSatisfy { m.offers[$0.id] != nil }
        } }
        when("the Get More Reels list", limit: 60, listDone) { MainActor.assumeIsolated {
            guard let m = GetMoreReelsWindow.model else { return }
            if case .failed(let message) = m.state { fail("the list did not load: \(one(message))"); return }
            log("list url=\(GetMoreReelsWindow.listURL.url.absoluteString) app=\(GetMoreReelsWindow.appVersion) entries=\(m.entries.count)")
            // the row's own second line (PackRow.details), and what its button says
            for e in m.entries {
                log("row \(e.id) version=\(e.version) size=\(e.size) offer=\(offerWord(m.offers[e.id])) details=\(PackRow.details(e))")
            }
            guard m.entries.contains(where: { $0.id == id }) else { fail("no row \(id) in the list"); return }
            guard m.offers[id] == .download else { fail("\(id) offers \(offerWord(m.offers[id])), not Download"); return }
            log("press Download \(id)")
            m.download(id)                                 // what the row's Download button calls
            var last = ""
            let start = Date()
            @MainActor func watch() {
                let now = "\(rowWord(m.rows[id])) offer=\(offerWord(m.offers[id]))"
                if now != last {
                    var extra = ""
                    if case .downloading(let got, let of)? = m.rows[id] { extra = " received=\(got) of=\(of)" }
                    log("state \(id) \(now)\(extra)")
                    last = now
                }
                if case .failed(let message)? = m.rows[id] { fail("the download failed: \(one(message))"); return }
                if (m.rows[id] ?? .idle) == .idle, case .installed(let v, let bundled)? = m.offers[id] {
                    log("row \(id) installed version=\(v) label=\(PackRow.installedLabel(bundled: bundled))")
                    when("the shelf to show it", limit: 30, { library.loaded && library.items.contains { $0.id == "pack:\(id)" } }) {
                        for i in library.items { log("shelf \(i.id) kind=\(i.kind == .added ? "added" : "bundled") title=\(i.title)") }
                        shot(NSApp.windows.first { $0.identifier?.rawValue == "get-more-reels" })
                        finish(0)
                    }
                    return
                }
                if Date().timeIntervalSince(start) > 120 { fail("the download did not finish in 120 s"); return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) { MainActor.assumeIsolated { watch() } }
            }
            watch()
        } }
    }

    // MARK: the reel maker (AC5, check 13)

    static func maker() {
        guard let path = value("--maker-save-as") else { fail("maker needs --maker-save-as <path>"); return }
        let want = URL(fileURLWithPath: path).standardizedFileURL.path
        // compared with symlinks resolved, each time: /private/tmp and /tmp are one folder, and a path resolves only once
        // the file exists
        func same(_ a: String, _ b: String) -> Bool {
            URL(fileURLWithPath: a).resolvingSymlinksInPath().path == URL(fileURLWithPath: b).resolvingSymlinksInPath().path
        }
        func doc() -> ReelMakerDocument? {
            NSDocumentController.shared.documents.lazy.compactMap { $0 as? ReelMakerDocument }
                .first { $0.fileURL.map { same($0.path, want) } ?? false }
        }
        // saved there, and the check quiet for a whole second after it
        var quietSince: Date? = nil
        when("the reel to be saved and checked", limit: 90, {
            guard let d = doc(), !d.model.checking, FileManager.default.fileExists(atPath: want) else { quietSince = nil; return false }
            if quietSince == nil { quietSince = Date() }
            return Date().timeIntervalSince(quietSince!) >= 1.0
        }) {
            guard let d = doc() else { return }
            let m = d.model
            log("maker saved=\(want) summary=\(m.checkSummary) problems=\(m.problems.count) fallbacks=\(m.fallbacks.count) notes=\(m.notes.count)")
            for p in m.problems { log("maker problem \(one(p))") }
            for f in m.fallbacks { log("maker fallback \(one(f))") }
            for n in m.notes { log("maker note \(one(n))") }
            log("maker list noted=\(Remembered.makerReels().contains { same($0, want) })")
            shot(d.windowControllers.first?.window)
            finish(0)
        }
    }
}
#endif

#if DEBUG
/// Debug only (RT1): the reading test. Two practice lines, then 40 real balloons and captions from the bundled packs, one
/// at a time in house text; the reader presses space when they have read each one, and the time from the picture
/// appearing to the press is kept. Escape stops early and keeps what was read. The times go to a file in Staged's
/// support folder (`Reading Test/`); nothing is sent anywhere. Help ▸ Reading Test…, or `--reading-test` at launch.
final class ReadingTestModel: ObservableObject {
    enum Stage: Equatable { case intro, showing, gap, done }
    @Published private(set) var stage = Stage.intro
    @Published private(set) var index = 0
    @Published private(set) var picture: NSImage? = nil
    @Published private(set) var saved: URL? = nil
    @Published private(set) var summary = ""
    private(set) var lines: [ReadingTest.Line] = []
    private var timed: [ReadingTest.Timed] = []
    private var shownAt: CFTimeInterval = 0
    private var started = Date()
    private var seed: UInt64 = 0
    /// Counts every line shown and every stop, so a blank's delayed picture never lands on a later line or test.
    private var generation = 0

    var total: Int { lines.count }
    var testCount: Int { lines.filter { $0.kind != "practice" }.count }
    /// "practice 1 of 2", "line 3 of 40"
    var counter: String {
        guard lines.indices.contains(index) else { return "" }
        let practice = ReadingTest.practice.count
        return index < practice ? "practice \(index + 1) of \(practice)" : "line \(index - practice + 1) of \(testCount)"
    }

    func start() {
        seed = UInt64(Date().timeIntervalSince1970 * 1000)
        lines = ReadingTest.practiceLines + ReadingTest.lines(packs: Library.bundledPacks, seed: seed)
        timed = []; index = 0; saved = nil; started = Date()
        debugLog("reading test: start, seed \(seed), \(lines.count) lines")
        show()
    }

    private func show() {
        guard lines.indices.contains(index) else { finish(complete: true); return }
        stage = .gap
        generation += 1
        let mine = generation
        let image = ReadingTest.image(lines[index], width: 1280).map { NSImage(cgImage: $0, size: NSSize(width: $0.width, height: $0.height)) }
        // a short blank between lines, so a new line is seen to arrive; a press in the gap does nothing
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self, self.stage == .gap, self.generation == mine else { return }
            self.picture = image
            self.stage = .showing
            // timed from the next screen refresh after the picture is set, not from the press
            DispatchQueue.main.async { self.shownAt = CACurrentMediaTime() }
        }
    }

    func space() {
        switch stage {
        case .intro: start()
        case .gap, .done: break   // an extra press after the last line does not start a new test
        case .showing:
            guard shownAt > 0 else { return }
            let s = CACurrentMediaTime() - shownAt
            shownAt = 0
            timed.append(.init(line: lines[index], seconds: (s * 1000).rounded() / 1000))
            debugLog("reading test: \(counter) \(lines[index].characters) chars \(String(format: "%.2f", s)) s")
            index += 1
            show()
        }
    }

    func escape() { if stage == .showing || stage == .gap { finish(complete: false) } }

    private func finish(complete: Bool) {
        stage = .done; picture = nil; generation += 1
        let r = ReadingTest.Result(started: ReadingTest.stamp(started), finished: ReadingTest.stamp(Date()), seed: seed,
                                   complete: complete, lines: timed)
        let read = timed.filter { $0.line.kind != "practice" }
        let ratios = read.map { $0.seconds / $0.line.formulaSeconds }.sorted()
        summary = ratios.isEmpty ? "No test lines were read."
            : "\(read.count) of \(testCount) lines read. Your median time was \(Int((100 * ratios[ratios.count / 2]).rounded()))% of what the player gives them now."
        // an isolated run (AC1) saves into its own store, never the real Application Support folder
        let place = Remembered.isolated ? Library.storeRoot?.appendingPathComponent("Reading Test", isDirectory: true) : ReadingTest.folder
        guard !timed.isEmpty, let folder = place else { return }
        do { saved = try ReadingTest.write(r, to: folder); debugLog("reading test: saved \(saved!.lastPathComponent), complete \(complete)") }
        catch { summary += " The file could not be saved: \(error.localizedDescription)"; debugLog("reading test: save failed: \(error)") }
    }
}

struct ReadingTestView: View {
    @ObservedObject var model: ReadingTestModel

    var body: some View {
        VStack(spacing: 14) {
            switch model.stage {
            case .intro:
                Spacer()
                Text("The reading test").font(.title)
                Text("Two practice lines, then \(40) lines from the bundled reels, one at a time, as the player draws them. Read each one as you would while watching, and press Space as soon as you have read it. Escape stops and keeps what you have read. About five minutes.")
                    .frame(maxWidth: 560).multilineTextAlignment(.center)
                Text("Your times are saved on this Mac, in Staged's support folder. Nothing is sent anywhere.")
                    .foregroundStyle(.secondary)
                Text("Press Space to start.").font(.headline)
                Spacer()
            case .showing, .gap:
                ZStack {
                    Color(red: 244 / 255, green: 239 / 255, blue: 225 / 255)
                    if model.stage == .showing, let p = model.picture {
                        Image(nsImage: p).resizable().aspectRatio(16 / 9, contentMode: .fit)
                    }
                }
                .aspectRatio(16 / 9, contentMode: .fit)
                .accessibilityIdentifier("readingTest.picture")
                Text(model.counter + "   ·   Space when read, Escape to stop").foregroundStyle(.secondary)
            case .done:
                Spacer()
                Text("Thank you.").font(.title)
                Text(model.summary).frame(maxWidth: 560).multilineTextAlignment(.center)
                if let url = model.saved {
                    Text("Saved as \(url.lastPathComponent) in Staged's support folder, Reading Test.").foregroundStyle(.secondary)
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                }
                Button("Take It Again") { model.start() }
                Spacer()
            }
        }
        .padding(20)
        .frame(minWidth: 960, minHeight: 620)
    }
}

enum ReadingTestWindow {
    static let model = ReadingTestModel()
    static var window: NSWindow?
    private static var monitor: Any?

    static func show() {
        if window == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: ReadingTestView(model: model)))
            w.styleMask = [.titled, .closable, .resizable, .miniaturizable]
            w.title = "Reading Test (Debug)"
            w.isReleasedWhenClosed = false
            w.setContentSize(NSSize(width: 1040, height: 660))
            w.identifier = NSUserInterfaceItemIdentifier("readingTest")
            w.center()
            window = w
            // Space and Escape in this window only
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
                guard e.window === window, e.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty else { return e }
                switch e.keyCode {
                case 49: if !e.isARepeat { model.space() }; return nil
                case 53: model.escape(); return nil
                default: return e
                }
            }
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    static func launchIfAsked() {
        let args = CommandLine.arguments
        guard args.contains("--reading-test") || args.contains("--reading-test-drive") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            show()
            // `--reading-test-drive`: presses Space every 0.7 s through the whole test, for checking it without a person
            if args.contains("--reading-test-drive") { drive(0) }
        }
    }

    private static func drive(_ n: Int) {
        guard n < 200, model.stage != .done || n == 0 else { debugLog("reading test drive: done after \(n) presses"); return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { model.space(); drive(n + 1) }
    }
}
#endif
