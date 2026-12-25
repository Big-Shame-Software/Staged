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
        return a.contains("--selftest") || a.contains("--ax-dump") || a.contains("--end-probe")
    }()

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
