import Foundation

// What an export is made from (HT1): a reel pack (all its lengths, or one) or a single reel file, read the same way by
// the app and by StageRender so both write the same bytes. The licence check lives here, in one place.

extension ReelExport {
    /// The app's version in the page ("Made with Staged 1.0"): major and minor only, nothing about the build. A test
    /// keeps it in step with Info.plist.
    public static let appVersion = "1.0"
    public static var madeWith: String { "Made with Staged \(appVersion)" }

    /// A reel ready to export: its title and credit, and the lengths in the order the page offers them.
    public struct Source: Equatable {
        public var title: String
        public var credit: String
        public var lengths: [Length]
        public static func == (a: Source, b: Source) -> Bool {
            a.title == b.title && a.credit == b.credit && a.lengths.map(\.name) == b.lengths.map(\.name) && a.lengths.map(\.path) == b.lengths.map(\.path)
        }
    }

    /// An export that isn't made, with a sentence for the person.
    public struct Refused: Error, Equatable { public let message: String }

    /// The lengths a pack offers, in its order, for the save panel's choice. Empty for a reel file.
    public static func lengthNames(_ url: URL) -> [String] {
        guard isPack(url), let info = ReelPack.readInfo(url) else { return [] }
        return info.lengths.map(\.length)
    }

    /// Why a reel can't be exported at all, known without reading its drawings: an older staging/1 reel draws another
    /// way (BACKLOG ht1-staging1). Nil when it can be tried; the licence check comes when it is exported.
    public static let olderReel = "This older kind of reel can't be saved as a web page yet."
    public static func notExportable(_ url: URL) -> String? {
        if isPack(url) { return nil }
        return HouseReel.peekIsHouseReel(url.path) ? nil : olderReel
    }

    /// The length of the pack at `pack` whose reel is the file at `reelPath`, if one is.
    public static func length(ofReel reelPath: String, inPack pack: URL) -> String? {
        guard isPack(pack), let info = ReelPack.readInfo(pack) else { return nil }
        let playing = URL(fileURLWithPath: reelPath).standardizedFileURL.path
        return info.lengths.first { pack.appendingPathComponent($0.reel).standardizedFileURL.path == playing }?.length
    }

    /// The pack a reel file sits in (`<pack>/reels/<file>`), if it is one: its licence covers the reel too.
    public static func enclosingPack(_ reel: URL) -> URL? {
        let dir = reel.deletingLastPathComponent()
        guard dir.lastPathComponent == "reels" else { return nil }
        let pack = dir.deletingLastPathComponent()
        return FileManager.default.fileExists(atPath: pack.appendingPathComponent("pack.json").path) && isPack(pack) ? pack : nil
    }

    /// The licence of the pack a reel file sits in, if any; a pack that can't be read refuses.
    static func enclosingLicences(_ reel: URL) throws -> [String] {
        guard let pack = enclosingPack(reel) else { return [] }
        guard let info = ReelPack.readInfo(pack) else { throw Refused(message: "The reel file this reel comes from can't be read.") }
        return info.licence.map { [$0] } ?? []
    }

    static func isPack(_ url: URL) -> Bool {
        var dir: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &dir) && dir.boolValue
    }

    /// The source for a pack folder or a reel file; `length` picks one of a pack's lengths (nil: all of them). Throws
    /// Refused when the pack can't be read, has no such length, or carries a licence (see `licenceRefusal`).
    public static func source(_ url: URL, length: String? = nil) throws -> Source {
        if isPack(url) {
            guard let info = ReelPack.readInfo(url) else { throw Refused(message: "This pack can't be read, so it can't be exported.") }
            if let r = licenceRefusal(info.licence.map { [$0] } ?? []) { throw r }
            var lengths: [Length] = []
            for l in info.lengths where length == nil || l.length == length {
                let rel = l.reel
                guard !rel.hasPrefix("/"), !rel.split(separator: "/").contains("..") else { continue }
                lengths.append(Length(name: l.length, path: url.appendingPathComponent(rel).path))
            }
            guard !lengths.isEmpty else {
                throw Refused(message: length.map { "This pack has no \($0) length to export." } ?? "This pack has no reel to export.")
            }
            return Source(title: info.title, credit: info.credit, lengths: lengths)
        }
        let path = url.path
        if let why = notExportable(url) { throw Refused(message: why) }
        if let r = licenceRefusal(try enclosingLicences(url)) { throw r }
        return Source(title: StageRunner.field("title", path: path), credit: StageRunner.field("credit", path: path),
                      lengths: [Length(name: length ?? "reel", path: path)])
    }

    /// Whether licences allow an export (HT1; the PM's ruling is pending, so this is the one place to change).
    /// FORMAT-2 gives a licence as free text, which can't say whether it allows sharing, so any licence on the pack or
    /// on a drawing the reel uses refuses the export, quoting it. A reel's `rights` notice is never a refusal: it is
    /// always carried.
    public static func licenceRefusal(_ licences: [String], sharing: Bool = false) -> Refused? {
        licenceRefusal(licences, what: sharing ? "be shared" : "be exported as a web page")
    }

    /// The same refusal for another kind of export, `what` saying what the reel can't do ("be exported as a video",
    /// VX1a). One rule for every export, so a licence that refuses one refuses them all.
    public static func licenceRefusal(_ licences: [String], what: String) -> Refused? {
        let found = licences.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard let first = found.first else { return nil }
        return Refused(message: "This reel can't \(what): its drawings carry a licence, \u{201C}\(first)\u{201D}, and Staged can't tell whether that allows sharing.")
    }

    /// The lengths the save panel starts on (the owner's pick, HT1): the trailer, and the length being watched if that
    /// is another; the first length when there is no trailer. In the pack's order.
    public static func defaultLengths(_ names: [String], watching: String?) -> [String] {
        guard let first = names.first else { return [] }
        let start = names.contains("trailer") ? "trailer" : first
        return names.filter { $0 == start || ($0 == watching && watching != nil) }
    }

    /// File ▸ Share Reel File… (HT1): the file to hand to the share sheet for a pack folder or a reel file. It is the
    /// stored file itself, never a copy or a rewrite. A pack or reel with any licence (on the pack, or on a drawing a
    /// reel uses) is refused, as for the web page; an older staging/1 reel has no drawings with licences.
    public static func shareFile(_ url: URL) throws -> URL {
        var licences: [String] = []
        if isPack(url) {
            guard let info = ReelPack.readInfo(url) else { throw Refused(message: "This reel file can't be read, so it can't be shared.") }
            if let l = info.licence { licences.append(l) }
            for l in info.lengths where !l.reel.hasPrefix("/") && !l.reel.split(separator: "/").contains("..") {
                guard let r = try? HouseReel(path: url.appendingPathComponent(l.reel).path) else {
                    throw Refused(message: "A reel in this reel file can't be read, so it can't be shared.")
                }
                licences += r.licences
            }
        } else {
            licences = try enclosingLicences(url)
            if HouseReel.peekIsHouseReel(url.path) {
                guard let r = try? HouseReel(path: url.path) else { throw Refused(message: "This reel can't be read, so it can't be shared.") }
                licences += r.licences
            }
        }
        if let r = licenceRefusal(licences, sharing: true) { throw r }
        return url
    }

    /// Writes the source's page to `url` (see `write(to:title:credit:lengths:…)`), refusing first if a drawing any of
    /// its lengths uses carries a licence.
    public static func write(_ source: Source, to url: URL, options: Options = Options(),
                             progress: ((Double) -> Void)? = nil, cancelled: (() -> Bool)? = nil) throws -> Stats {
        var licences: [String] = []
        for l in source.lengths {
            let reel = try HouseReel(path: l.path)
            licences += reel.licences
            licences += try enclosingLicences(URL(fileURLWithPath: l.path))
        }
        if let r = licenceRefusal(licences) { throw r }
        return try write(to: url, title: source.title, credit: source.credit, lengths: source.lengths, options: options,
                         progress: progress, cancelled: cancelled)
    }
}
