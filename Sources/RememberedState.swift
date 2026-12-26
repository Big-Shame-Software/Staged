import AppKit
import Foundation

/// What Staged remembers between launches (Phase 5). Every key starts with "staged." and nothing here touches a
/// "hulot." key. Opened files are stored as bookmark data, so a moved file still resolves.
enum Remembered {
    static let lastReelKey = "staged.lastReel"     // "bundled", "example:<file name>", or the id of an opened file
    static let timeKey = "staged.time"               // seconds into the film
    static let shotKey = "staged.shot"               // "wide", "middle" or "close"; absent: each scene's own
    static let speedKey = "staged.speed"             // saved always; used at launch only when keep speed is on
    static let readingSpeedKey = "staged.readingSpeed" // "slower", "standard" or "faster" (RT1); absent: standard
    static let stepThroughKey = "staged.stepThrough"   // Bool: step through the words (SP1); absent: off
    static let openedKey = "staged.opened"           // [[String: Any]]: id, name, path, bookmark
    static let frameKey = "staged.windowFrame"       // the window's frame, as a rect string
    static let sidebarKey = "staged.sidebarWidth"    // the sidebar's width, in points
    static let lengthsKey = "staged.lengths"         // [String: String]: shelf item id to the length chosen last (G2)
    static let makerReelsKey = "staged.makerReels"   // [String]: paths of reels the maker opened or saved, newest first (RM5b)
    static let makerReelsMax = 100

    /// The reels the maker has used, newest first; a removed pack's stock stays if one of them uses it (D-0070).
    static func makerReels() -> [String] { UserDefaults.standard.stringArray(forKey: makerReelsKey) ?? [] }

    /// Notes a reel the maker opened or saved: first in the list, once, at most `makerReelsMax` kept.
    static func noteMakerReel(_ url: URL) {
        guard !muted, url.isFileURL else { return }
        let path = url.standardizedFileURL.path
        var list = makerReels().filter { $0 != path }
        list.insert(path, at: 0)
        UserDefaults.standard.set(Array(list.prefix(makerReelsMax)), forKey: makerReelsKey)
    }

    /// Changes are saved only in a normal run. A self-test or an accessibility dump must not change the owner's state,
    /// and after a Debug reset nothing is saved until the app is launched again.
    /// (`--end-probe` is a Debug launch argument, HT2; a Release build has no reason to be given it.)
    static var muted: Bool = {
        let a = CommandLine.arguments
        return a.contains("--selftest") || a.contains("--ax-dump") || a.contains("--end-probe") || isolated
    }()

    /// Debug only: `--isolated` (AC1, D-0081), for the release checks. It mutes every save above, and the writes that
    /// used to go round `Remembered` go through it: the reading speed, keep speed, the sidebar's width. Window frames,
    /// window restoration, recent documents and the reading test's folder are switched off or moved to `--store`
    /// (`isolateWindows`, `openFile`, `ReadingTestModel`). It needs `--store <folder>`, or the app quits at launch.
    /// Give it last, or before another flag: AppKit reads `-name value` pairs from the arguments, so `--isolated <x>`
    /// pairs the two and can leave the next argument on its own, to be opened as a file.
    /// It is belt and braces: the release checks also run a copy with its own bundle id, the real wall.
    #if DEBUG
    static let isolated = CommandLine.arguments.contains("--isolated")
    #else
    static let isolated = false
    #endif

    /// "Keep playback speed when switching reels" (Settings). A muted run keeps a change for this run only; a normal
    /// run saves it under `keepSpeedKey`, as before.
    static var sessionKeepSpeed: Bool? = nil
    static var keepSpeed: Bool { sessionKeepSpeed ?? UserDefaults.standard.bool(forKey: keepSpeedKey) }
    /// nil clears the setting (back to the default, off).
    static func setKeepSpeed(_ on: Bool?) {
        if muted { sessionKeepSpeed = on ?? false } else { set(on, keepSpeedKey) }
    }

    #if DEBUG
    /// `--isolated`: stops AppKit's and SwiftUI's own window-frame saves and window restoration, which write to the
    /// defaults (and Saved Application State) without asking `Remembered`. Each window is caught as it updates, before
    /// a person or a check can move it. Then checks the store: no `--store`, no run.
    static func isolateWindows() {
        guard isolated else { return }
        let a = CommandLine.arguments
        guard let i = a.firstIndex(of: "--store"), a.count > i + 1 else {
            debugLog("isolated: refused: --isolated needs --store <folder>")
            exit(2)
        }
        UserDefaults.standard.register(defaults: ["NSQuitAlwaysKeepsWindows": false])   // registration domain: not saved
        for name in [NSWindow.didUpdateNotification, NSWindow.didBecomeKeyNotification, NSWindow.didBecomeMainNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { n in
                guard let w = n.object as? NSWindow else { return }
                if !w.frameAutosaveName.isEmpty { w.setFrameAutosaveName("") }
                if w.isRestorable { w.isRestorable = false }
            }
        }
        debugLog("isolated: defaults \(Bundle.main.bundleIdentifier ?? "-"), store \(a[i + 1]); nothing is saved")
    }
    #endif

    /// One opened file, as stored.
    struct Record {
        let id: String
        let name: String
        let path: String
        let bookmark: Data
    }

    static func records() -> [Record] {
        let raw = UserDefaults.standard.array(forKey: openedKey) as? [[String: Any]] ?? []
        return raw.compactMap { d in
            guard let id = d["id"] as? String, let name = d["name"] as? String,
                  let path = d["path"] as? String, let bookmark = d["bookmark"] as? Data else { return nil }
            return Record(id: id, name: name, path: path, bookmark: bookmark)
        }
    }

    static func saveRecords(_ list: [Record]) {
        guard !muted else { return }
        let raw: [[String: Any]] = list.map { ["id": $0.id, "name": $0.name, "path": $0.path, "bookmark": $0.bookmark] }
        UserDefaults.standard.set(raw, forKey: openedKey)
    }

    static func set(_ value: Any?, _ key: String) {
        guard !muted else { return }
        if let v = value { UserDefaults.standard.set(v, forKey: key) } else { UserDefaults.standard.removeObject(forKey: key) }
    }

    #if DEBUG
    /// Debug only: removes every "staged." key and stops saving for the rest of this run.
    static func resetAll() {
        let d = UserDefaults.standard
        for key in d.dictionaryRepresentation().keys where key.hasPrefix("staged.") { d.removeObject(forKey: key) }
        // Window frames too, so a reset really starts fresh: the main window's frame and any window frames SwiftUI kept
        // for this app. The Settings window's frame is not this app's to clear here.
        for key in d.dictionaryRepresentation().keys where key == "NSWindow Frame main" || key.hasPrefix("NSWindow Frame SwiftUI.WindowGroup<Staged.") {
            d.removeObject(forKey: key)
        }
        muted = true
    }
    #endif
}
