import Foundation

// The stock drawings that saved reels use (RM5b, D-0070). `PackStore.remove` keeps a stock drawing a saved reel uses
// only if its caller passes the id in `savedReelUses`; this reads the reels the app knows of and the drafts open in the
// reel maker and returns those ids. It keeps more rather than less: a reel with a catalogue of its own counts too, and
// it never throws, so a reel it can't read just adds nothing.

public enum SavedReelUses {
    /// The union of `uses` over every readable reel file and every in-memory draft. A file is read only if it exists, is
    /// a plain file once any link is followed (not a folder), is no bigger than a reel may be, and isn't inside an `excluding`
    /// folder (the store's Packs folder, the app). A path listed twice is read once. One file at a time; nothing is kept.
    public static func collect(files: [URL], drafts: [Data], excluding: [URL]) -> Set<String> {
        var out: Set<String> = []
        let skipped = excluding.map { dir -> String in
            let p = dir.resolvingSymlinksInPath().standardizedFileURL.path
            return p.hasSuffix("/") ? p : p + "/"
        }
        var seen: Set<String> = []
        for url in files where url.isFileURL {
            let path = url.standardizedFileURL.path
            guard seen.insert(path).inserted else { continue }
            let real = url.resolvingSymlinksInPath().standardizedFileURL.path
            if skipped.contains(where: { real.hasPrefix($0) || path.hasPrefix($0) }) { continue }
            // a reel reached through a link is read where the link points (keeping more, never less)
            guard case .file(let size) = ReelPack.kind(of: real), size <= ReelPack.Limits.standard.maxReelBytes else { continue }
            autoreleasepool {
                if let data = FileManager.default.contents(atPath: real) { out.formUnion(uses(in: data)) }
            }
        }
        for d in drafts where d.count <= ReelPack.Limits.standard.maxReelBytes { out.formUnion(uses(in: d)) }
        return out
    }

    private static func uses(in data: Data) -> [String] {
        guard let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return [] }
        return ReelPack.uses(of: top)
    }
}
