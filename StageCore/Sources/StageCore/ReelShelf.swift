import CoreGraphics
import Foundation

// The shelf (G1): the reels the reel library lists. Added reels are the installed packs under `<store>/Packs/`, and
// bundled reels are what the app ships with (P3, D-0048): its own reel files and the starter set's packs, which are
// read in place from the app. Everything here only reads: nothing is constructed, created,
// locked or changed, so a shelf read never touches the pack store (`PackStore` is never built to read it).

/// One length of a reel on the shelf (G2): a pack's trailer, summary, abridged or full, in pack order (FORMAT-2 13.1).
public struct ShelfLength: Equatable, Identifiable {
    /// The pack's word: "trailer", "summary", "abridged", "full".
    public let length: String
    /// The display word: "Trailer".
    public let word: String
    /// That length's reel.
    public let reel: URL
    /// The pack's running time; nil for a bundled reel, which doesn't say.
    public let seconds: Double?
    /// The pack's `spoilers` mark: true when this length shows the ending.
    public let spoilers: Bool

    public var id: String { length }
    /// The running time in plain words ("1 min 35 s"), or nil when the reel doesn't say.
    public var time: String? { seconds.map(ReelShelf.runningTime) }
    /// The words shown for a length that gives the ending away, nil for one that doesn't. Words, never colour alone.
    public var endingNote: String? { spoilers ? ReelShelf.endingNote : nil }
}

/// One reel on the shelf: an installed pack, or a reel the app ships with.
public struct ShelfItem: Identifiable, Equatable {
    public enum Kind: Equatable { case added, bundled }
    /// "pack:<pack id>" for a pack (added or bundled), "bundled:<file name>" for a bundled reel file.
    public let id: String
    public let kind: Kind
    public let title: String
    /// The display words of the lengths, in pack order ("Trailer", "Summary", "Abridged", "Full").
    public let lengths: [String]
    /// The reel to play: a pack's first length's reel, or a bundled reel's own file.
    public let reel: URL
    /// A pack's cover.png when it is a plain file; nil for a bundled reel file (drawn instead).
    public let cover: URL?
    /// Packs only, added or bundled.
    public let packID: String?
    /// Packs only: the installed folder, or the bundled pack read in place in the app.
    public let packFolder: URL?
    /// Packs only.
    public let version: Int?
    /// "Not from Big Shame Software" (FORMAT-2 13.6), from the store's origins file.
    public let outside: Bool
    /// Every length, in pack order; the first is the default (G2). A bundled reel file has one, "Full".
    public let choices: [ShelfLength]

    public var removable: Bool { kind == .added }
    /// More than one length: the shelf offers them before playing. One length plays at once.
    public var offersChoice: Bool { choices.count > 1 }
    public var lengthsLine: String { lengths.joined(separator: " · ") }
}

public enum ReelShelf {
    public static let originsFormat = "staged-origins/1"
    /// The note on a length marked `"spoilers": true`.
    public static let endingNote = "Shows the ending"

    /// A running time in plain words, rounded to the second: "23 s", "1 min 35 s", "5 min", "1 h 2 min 3 s".
    /// Parts that are 0 are left out; under half a second (or not a number) reads "0 s".
    public static func runningTime(_ seconds: Double) -> String {
        let total = seconds.isFinite && seconds > 0 ? Int(seconds.rounded()) : 0
        let h = total / 3600, m = total % 3600 / 60, s = total % 60
        var parts: [String] = []
        if h > 0 { parts.append("\(h) h") }
        if m > 0 { parts.append("\(m) min") }
        if s > 0 || parts.isEmpty { parts.append("\(s) s") }
        return parts.joined(separator: " ")
    }

    /// Which length the choice starts on: the one played last time, if the reel still has it, else the first
    /// (the trailer, when there is one). A reel never opened has nothing remembered, so it starts on the first.
    public static func defaultChoice(_ item: ShelfItem, remembered: String?) -> ShelfLength? {
        if let r = remembered, let hit = item.choices.first(where: { $0.length == r }) { return hit }
        return item.choices.first
    }
    static let maxOriginsBytes = 1_000_000

    /// "trailer" becomes "Trailer"; a word not in the list is capitalised as it is.
    public static func lengthWord(_ length: String) -> String {
        length.prefix(1).uppercased() + length.dropFirst()
    }

    /// How the player remembers a reel's length as the last one open: the item's id for its first length (as G1 kept
    /// it, so an older saved key still finds the reel), and "<id>#<length>" for any other.
    public static func playKey(_ item: ShelfItem, _ length: ShelfLength) -> String {
        item.choices.first == length ? item.id : "\(item.id)#\(length.length)"
    }

    /// The item and length a key from `playKey` names, if the shelf still has them.
    public static func find(key: String, in items: [ShelfItem]) -> (item: ShelfItem, length: ShelfLength)? {
        for item in items {
            for l in item.choices where playKey(item, l) == key { return (item, l) }
        }
        return nil
    }

    /// The installed packs under `<root>/Packs/`, sorted by title. Nil root, or a folder that isn't a store, gives [].
    /// Links, files and folders whose names aren't slugs are skipped, as are packs whose pack.json can't be read, whose
    /// id is not the folder's name, or that have no lengths. Reads only.
    public static func added(storeRoot: URL?) -> [ShelfItem] {
        guard let root = storeRoot, PackStore.isStore(root) else { return [] }
        let packs = root.appendingPathComponent("Packs", isDirectory: true)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: packs.path)) ?? []
        let outside = outsidePacks(storeRoot: root)
        var out: [ShelfItem] = []
        for name in names.sorted() where ReelPack.isSlug(name) {
            let folder = packs.appendingPathComponent(name, isDirectory: true)
            guard let item = packItem(folder, kind: .added, outside: outside), item.packID == name else { continue }
            out.append(item)
        }
        return sortedByTitle(out)
    }

    /// One pack as a shelf item, read from its pack.json; nil if it isn't a folder, its pack.json can't be read, it has
    /// no lengths, or a length's reel would lie outside the pack (a hand-edited store can't point elsewhere). Reads only.
    static func packItem(_ folder: URL, kind: ShelfItem.Kind, outside: Set<String>) -> ShelfItem? {
        guard case .folder = ReelPack.kind(of: folder.path), let info = ReelPack.readInfo(folder),
              let first = info.lengths.first else { return nil }
        let inside = folder.standardizedFileURL.path + "/"
        let reel = folder.appendingPathComponent(first.reel).standardizedFileURL
        let choices = info.lengths.map { l in
            ShelfLength(length: l.length, word: lengthWord(l.length),
                        reel: folder.appendingPathComponent(l.reel).standardizedFileURL,
                        seconds: l.seconds, spoilers: l.spoilers)
        }
        guard reel.path.hasPrefix(inside), choices.allSatisfy({ $0.reel.path.hasPrefix(inside) }) else { return nil }
        let cover = folder.appendingPathComponent("cover.png")
        var coverURL: URL?
        if case .file = ReelPack.kind(of: cover.path) { coverURL = cover }
        return ShelfItem(id: "pack:\(info.id)", kind: kind, title: info.title,
                         lengths: info.lengths.map { lengthWord($0.length) },
                         reel: reel, cover: coverURL,
                         packID: info.id, packFolder: folder, version: info.version,
                         outside: kind == .added && outside.contains(info.id), choices: choices)
    }

    /// The packs the app ships with (P3, D-0048), read in place: each is listed as it is, with its cover and every
    /// length, and can't be removed. Never "not from Big Shame Software". Sorted by title. Reads only; the checks
    /// (FORMAT-2 13.5) are the store's and the tests', since a bundled pack is part of the signed app.
    public static func bundledPacks(_ packs: [URL]) -> [ShelfItem] {
        sortedByTitle(packs.compactMap { packItem($0, kind: .bundled, outside: []) })
    }

    /// What the app ships with, in its Resources folder (P3, D-0048): its own reel files (`<resources>/*.reel`, not in a
    /// subfolder) and the starter set's packs (`<resources>/Packs/*.stagedreel`, plain folders). The house productions
    /// in `<resources>/productions/` are not on the shelf, except the file names given in `showcase` (by default
    /// `ReelShelf.showcase`). Each list sorted
    /// by file name. Reads only.
    /// House productions kept on the shelf as a showcase (owner, P3 deck, 2026-12-21: keep House stock).
    public static let showcase = ["stock.reel"]

    public static func starter(resources: URL, showcase: [String] = showcase) -> (reels: [URL], packs: [URL]) {
        let fm = FileManager.default
        func list(_ folder: URL, _ ext: String) -> [URL] {
            ((try? fm.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
                .filter { ($0 as NSString).pathExtension == ext && !$0.hasPrefix(".") }
                .map { folder.appendingPathComponent($0) }
        }
        let reels = list(resources, "reel").filter { if case .file = ReelPack.kind(of: $0.path) { return true }; return false }
        let shown = showcase.map { resources.appendingPathComponent("productions/\($0)") }
            .filter { if case .file = ReelPack.kind(of: $0.path) { return true }; return false }
        let packs = list(resources.appendingPathComponent("Packs", isDirectory: true), "stagedreel")
            .filter { if case .folder = ReelPack.kind(of: $0.path) { return true }; return false }
        return (reels + shown, packs)
    }

    /// One item per bundled reel file: the title is the reel's top-level "title" (the file name if that is empty).
    /// Its only length is "Full". Sorted by title.
    public static func bundled(_ reels: [URL]) -> [ShelfItem] {
        sortedByTitle(reels.map { url in
            let title = StageRunner.field("title", path: url.path).trimmingCharacters(in: .whitespacesAndNewlines)
            return ShelfItem(id: "bundled:\(url.lastPathComponent)", kind: .bundled,
                             title: title.isEmpty ? url.lastPathComponent : title, lengths: ["Full"], reel: url,
                             cover: nil, packID: nil, packFolder: nil, version: nil, outside: false,
                             choices: [ShelfLength(length: "full", word: "Full", reel: url, seconds: nil, spoilers: false)])
        })
    }

    /// The shelf: the added packs sorted by title, then what comes with the app (bundled packs and reel files) sorted by
    /// title. A pack both bundled and added is listed once: the added copy when its version is higher (an update), the
    /// bundled one otherwise.
    public static func load(bundledReels: [URL], bundledPacks packs: [URL] = [], storeRoot: URL?) -> [ShelfItem] {
        let installed = added(storeRoot: storeRoot)
        let shipped = bundledPacks(packs)
        let newer = Set(installed.filter { a in
            shipped.contains { $0.packID == a.packID && ($0.version ?? 0) < (a.version ?? 0) }
        }.map(\.id))
        let covered = Set(shipped.map(\.id)).subtracting(newer)
        return installed.filter { !covered.contains($0.id) }
            + sortedByTitle(shipped.filter { !newer.contains($0.id) } + bundled(bundledReels))
    }

    /// Pack ids the store's origins file marks as not from Big Shame Software. The file is `<root>/origins.json`, a
    /// plain file of at most 1 MB, in the form `{"format": "staged-origins/1", "outside": {"<pack id>": "<source>"}}`.
    /// A wrong format, a missing or unreadable file, bad JSON, and any id that is not a slug give nothing for that
    /// entry. Reads only.
    public static func outsidePacks(storeRoot: URL) -> Set<String> {
        let path = storeRoot.appendingPathComponent("origins.json").path
        guard case .file(let size) = ReelPack.kind(of: path), size <= maxOriginsBytes,
              let data = FileManager.default.contents(atPath: path),
              let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              top["format"] as? String == originsFormat,
              let outside = top["outside"] as? [String: Any] else { return [] }
        return Set(outside.compactMap { id, source in
            ReelPack.isSlug(id) && source is String ? id : nil
        })
    }

    /// The first scene of a reel at time 0, drawn the way the player draws it, without going through StageRunner (so
    /// the player's open reel is not touched). A house reel is drawn `width` wide; a staging/1 reel draws at its own
    /// size and ignores `width`. The logs the drawing writes to (fallbacks, cast problems) are put back as they were.
    /// Not thread-safe, like the rest of the engine: call it on one thread, as the player does.
    public static func firstScene(of reel: URL, width: CGFloat) -> CGImage? {
        let path = reel.path
        let savedFallbacks = stageFallbackLog, savedProblems = stageCastProblems
        defer { stageFallbackLog = savedFallbacks; stageCastProblems = savedProblems }
        if HouseReel.peekIsHouseReel(path) {
            guard let house = try? HouseReel(path: path) else { return nil }
            return house.image(scene: 0, t: house.lead(scene: 0), width: width)
        }
        guard let scenes = try? StagePlay.load(path).scenes, let first = scenes.first else { return nil }
        // the same sky and snow rules as StageRunner.open
        var skies: [StageSky] = []
        var animateSnow = false
        if let data = FileManager.default.contents(atPath: path),
           let top = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            animateSnow = [StageSkyBlock.format, "staging/1.2"].contains(top["format"] as? String ?? "")
            skies = StageSkyBlock.parse(top).skies
        }
        let reelTotal = scenes.reduce(0) { $0 + StagePlay.duration($1) }
        return StagePlay.image(first, t: 0, shot: nil, clock: 0, sky: skies, reelTotal: reelTotal, builtBefore: [],
                               animateSnow: animateSnow, arrivals: StageSeat.arrivals(scenes, 0),
                               inside: StageSeat.inside(scenes, 0))
    }

    // MARK: sorting

    /// Case- and diacritic-insensitive, numbers compared by value; ties broken by id so the order is stable.
    static func sortedByTitle(_ items: [ShelfItem]) -> [ShelfItem] {
        items.sorted { a, b in
            let c = a.title.compare(b.title, options: [.caseInsensitive, .diacriticInsensitive, .numeric])
            if c != .orderedSame { return c == .orderedAscending }
            return a.id < b.id
        }
    }
}

/// The length chosen last for each reel (G2), so the choice starts there next time. Keyed by the shelf item's id
/// ("pack:plan-9"). Only lengths the reel has are kept; a reel with one length is never remembered (it has no
/// choice). The app keeps `chosen` in its defaults; nothing here reads or writes them.
public struct LengthMemory: Equatable {
    public private(set) var chosen: [String: String]

    public init(_ chosen: [String: String] = [:]) { self.chosen = chosen }

    /// What was chosen last for this reel, if it still has that length.
    public func last(for item: ShelfItem) -> String? {
        guard let l = chosen[item.id], item.choices.contains(where: { $0.length == l }) else { return nil }
        return l
    }

    /// Notes a choice. A length the reel doesn't offer, or a reel with no choice, changes nothing.
    public mutating func remember(_ length: String, for item: ShelfItem) {
        guard item.offersChoice, item.choices.contains(where: { $0.length == length }) else { return }
        chosen[item.id] = length
    }

    /// A removed reel forgets its choice, so adding it again starts on its first length.
    public mutating func forget(_ itemID: String) { chosen[itemID] = nil }
}
