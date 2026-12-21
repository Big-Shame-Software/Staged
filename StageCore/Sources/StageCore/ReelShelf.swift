import CoreGraphics
import Foundation

// The shelf (G1): the reels the reel library lists. Added reels are the installed packs under `<store>/Packs/`, and
// bundled reels are the reel files the app ships with. Everything here only reads: nothing is constructed, created,
// locked or changed, so a shelf read never touches the pack store (`PackStore` is never built to read it).

/// One reel on the shelf: an installed pack, or a reel the app ships with.
public struct ShelfItem: Identifiable, Equatable {
    public enum Kind: Equatable { case added, bundled }
    /// "pack:<pack id>" for an added pack, "bundled:<file name>" for a bundled reel.
    public let id: String
    public let kind: Kind
    public let title: String
    /// The display words of the lengths, in pack order ("Trailer", "Summary", "Abridged", "Full").
    public let lengths: [String]
    /// The reel to play: an added pack's first length's reel, or a bundled reel's own file.
    public let reel: URL
    /// An added pack's cover.png when it is a plain file; nil for a bundled reel (drawn instead).
    public let cover: URL?
    /// Added packs only.
    public let packID: String?
    /// Added packs only.
    public let packFolder: URL?
    /// Added packs only.
    public let version: Int?
    /// "Not from Big Shame Software" (FORMAT-2 13.6), from the store's origins file.
    public let outside: Bool

    public var removable: Bool { kind == .added }
    public var lengthsLine: String { lengths.joined(separator: " · ") }
}

public enum ReelShelf {
    public static let originsFormat = "staged-origins/1"
    static let maxOriginsBytes = 1_000_000

    /// "trailer" becomes "Trailer"; a word not in the list is capitalised as it is.
    public static func lengthWord(_ length: String) -> String {
        length.prefix(1).uppercased() + length.dropFirst()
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
            guard case .folder = ReelPack.kind(of: folder.path), let info = ReelPack.readInfo(folder),
                  info.id == name, let first = info.lengths.first,
                  let reel = Optional(folder.appendingPathComponent(first.reel).standardizedFileURL),
                  reel.path.hasPrefix(folder.standardizedFileURL.path + "/") else { continue }   // a hand-edited store can't point outside the pack
            let cover = folder.appendingPathComponent("cover.png")
            var coverURL: URL?
            if case .file = ReelPack.kind(of: cover.path) { coverURL = cover }
            out.append(ShelfItem(id: "pack:\(info.id)", kind: .added, title: info.title,
                                 lengths: info.lengths.map { lengthWord($0.length) },
                                 reel: reel, cover: coverURL,
                                 packID: info.id, packFolder: folder, version: info.version,
                                 outside: outside.contains(info.id)))
        }
        return sortedByTitle(out)
    }

    /// One item per bundled reel file: the title is the reel's top-level "title" (the file name if that is empty).
    /// Its only length is "Full". Sorted by title.
    public static func bundled(_ reels: [URL]) -> [ShelfItem] {
        sortedByTitle(reels.map { url in
            let title = StageRunner.field("title", path: url.path).trimmingCharacters(in: .whitespacesAndNewlines)
            return ShelfItem(id: "bundled:\(url.lastPathComponent)", kind: .bundled,
                             title: title.isEmpty ? url.lastPathComponent : title, lengths: ["Full"], reel: url,
                             cover: nil, packID: nil, packFolder: nil, version: nil, outside: false)
        })
    }

    /// The shelf: the added packs sorted by title, then the bundled reels sorted by title.
    public static func load(bundledReels: [URL], storeRoot: URL?) -> [ShelfItem] {
        added(storeRoot: storeRoot) + bundled(bundledReels)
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
            return house.image(scene: 0, t: 0, width: width)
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
