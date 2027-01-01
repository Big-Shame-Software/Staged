import Foundation

// The pack store (FORMAT-2 13.3 and 13.4): installed reel packs under `<root>/Packs/<id>/`, and the on-device
// catalogue `<root>/Catalogue/` that holds the stock drawings of every installed and bundled pack. Every change is
// made in `<root>/.work/` and moved in with one rename, so a refused or interrupted install leaves the root as it was.
// A lock file keeps two processes from changing the store at once. Bundled packs are read where they are, through
// the same checks and the same stock merge as an install.

public final class PackStore: @unchecked Sendable {
    public struct Entry: Equatable {
        public let id: String
        public let version: Int
        public let title: String
        public let lengths: [ReelPack.Length]
        public let url: URL
        public let readInPlace: Bool
    }

    public enum InstallResult {
        case installed(Entry)
        case updated(Entry, from: Int)
        case alreadyInstalled(Entry)
    }

    /// A pack the store would not take, or a removal it would not do.
    public struct Refused: Error {
        public let problems: [String]
    }

    public static let indexFormat = "staged-catalogue/1"

    public let root: URL
    let limits: ReelPack.Limits
    let packsDir: URL, catalogueDir: URL, workDir: URL, lockURL: URL
    public private(set) var bundledProblems: [String: [String]] = [:]
    private var bundled: [String: (entry: Entry, drawings: [ReelPack.Drawing])] = [:]
    private let cacheLock = NSLock()
    private var listCache: [String: Set<String>] = [:]

    struct IndexEntry { var id: String; var sha256: String; var packs: [String] }

    public init(root: URL, bundled bundledPacks: [URL] = [], limits: ReelPack.Limits = .standard) throws {
        self.root = root
        self.limits = limits
        packsDir = root.appendingPathComponent("Packs", isDirectory: true)
        catalogueDir = root.appendingPathComponent("Catalogue", isDirectory: true)
        workDir = root.appendingPathComponent(".work", isDirectory: true)
        lockURL = root.appendingPathComponent(".lock")
        let fm = FileManager.default
        for d in [root, packsDir, catalogueDir.appendingPathComponent("recipes", isDirectory: true), workDir] {
            try fm.createDirectory(at: d, withIntermediateDirectories: true)
        }
        try withLock {
            for name in (try? fm.contentsOfDirectory(atPath: workDir.path)) ?? [] {
                try fm.removeItem(at: workDir.appendingPathComponent(name))
            }
            if (try? readIndex()) == nil { try rebuildFromPacks() }
            for url in bundledPacks {
                let key = url.lastPathComponent
                let report = ReelPack.check(url, limits: limits, installedStock: try installedStock(), installedRecipe: installedRecipeData)
                guard report.ok, let info = report.info else { bundledProblems[key] = report.problems; continue }
                do { try merge(report.drawings.filter { $0.share == .stock }, from: url, packID: info.id) }
                catch let r as Refused { bundledProblems[key] = r.problems; continue }
                bundled[info.id] = (Entry(id: info.id, version: info.version, title: info.title, lengths: info.lengths,
                                          url: url, readInPlace: true), report.drawings)
            }
        }
    }

    /// Whether the folder looks like a store: `Packs` and `Catalogue` are folders in it. Reads only.
    public static func isStore(_ root: URL) -> Bool {
        for n in ["Packs", "Catalogue"] { guard case .folder = ReelPack.kind(of: root.appendingPathComponent(n).path) else { return false } }
        return true
    }

    /// Stock id to SHA-256 from the store's index, for `ReelPack.check`. Reads only: nothing is created, locked or
    /// cleared. Nil if the folder is no store or the index can't be read.
    public static func installedStock(root: URL) -> [String: String]? {
        guard isStore(root) else { return nil }
        let path = root.appendingPathComponent("Catalogue/catalogue.json").path
        guard case .file(let size) = ReelPack.kind(of: path), size <= ReelPack.Limits.standard.maxSmallFileBytes,
              let data = FileManager.default.contents(atPath: path), let list = parseIndex(data) else { return nil }
        return Dictionary(list.map { ($0.id, $0.sha256) }, uniquingKeysWith: { a, _ in a })
    }

    /// One pack's share of the catalogue: the stock drawings the index records as held by that pack.
    public struct PackStock: Equatable {
        public let id: String
        /// The pack's title from `Packs/<id>/pack.json`, or nil when the pack isn't installed there (a bundled pack).
        public let title: String?
        public let drawings: [String]
    }

    /// The stock drawings of `Catalogue/`, grouped by the packs that hold them (G3's catalogue window), packs and
    /// drawings sorted by id. A drawing two packs share is listed under both. Reads only, like `installedStock(root:)`:
    /// nothing is created, locked or cleared. Nil if the folder is no store or the index can't be read.
    public static func stockByPack(root: URL) -> [PackStock]? {
        guard isStore(root) else { return nil }
        let path = root.appendingPathComponent("Catalogue/catalogue.json").path
        guard case .file(let size) = ReelPack.kind(of: path), size <= ReelPack.Limits.standard.maxSmallFileBytes,
              let data = FileManager.default.contents(atPath: path), let list = parseIndex(data) else { return nil }
        var byPack: [String: Set<String>] = [:]
        for e in list { for p in e.packs { byPack[p, default: []].insert(e.id) } }
        return byPack.keys.sorted().map { id in
            let title = ReelPack.isSlug(id) ? ReelPack.readInfo(root.appendingPathComponent("Packs/\(id)", isDirectory: true))
                .flatMap { $0.id == id ? $0.title : nil } : nil
            return PackStock(id: id, title: title, drawings: byPack[id]!.sorted())
        }
    }

    /// `<Application Support>/Staged`; nothing is created.
    public static func applicationSupportRoot() -> URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Staged", isDirectory: true)
    }

    // MARK: asking

    public func list() -> [Entry] {
        var out: [String: Entry] = [:]
        for (id, b) in bundled { out[id] = b.entry }
        for e in installedEntries() { out[e.id] = e }
        return out.values.sorted { $0.id < $1.id }
    }

    public func catalogue() -> [(id: String, sha256: String)] {
        ((try? readIndex()) ?? []).map { ($0.id, $0.sha256) }
    }

    /// The drawing file for a catalogue path (FORMAT-2 13.3): the named pack's own catalogue first (only drawings its
    /// catalogue.json lists), then `Catalogue/`. With no pack, `Catalogue/` only.
    public func resolve(_ use: String, pack: String?) -> URL? {
        guard isCataloguePath(use) else { return nil }
        let fm = FileManager.default
        if let pack, let e = list().first(where: { $0.id == pack }), packDrawingIDs(e.url).contains(use) {
            let u = e.url.appendingPathComponent("catalogue/recipes/\(use).json")
            if case .file = ReelPack.kind(of: u.path) { return u }
        }
        let u = catalogueDir.appendingPathComponent("recipes/\(use).json")
        if case .file = ReelPack.kind(of: u.path), fm.isReadableFile(atPath: u.path) { return u }
        return nil
    }

    // MARK: install

    @discardableResult
    public func install(_ pack: URL) throws -> InstallResult {
        try withLock {
            let fm = FileManager.default
            let work = workDir.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try fm.createDirectory(at: work, withIntermediateDirectories: false)
            defer { try? fm.removeItem(at: work) }
            let copy = work.appendingPathComponent("pack", isDirectory: true)

            var copier = Copier(limits: limits)
            switch ReelPack.kind(of: pack.standardizedFileURL.path) {
            case .folder: try copier.copyFolder(pack.standardizedFileURL.path, to: copy.path)
            case .link: throw Refused(problems: ["the pack is a symlink"])
            case .missing: throw Refused(problems: ["the pack is not there"])
            default: throw Refused(problems: ["the pack is not a folder"])
            }
            if !copier.problems.isEmpty { throw Refused(problems: copier.problems.final) }

            let stock = try installedStock()
            let report = ReelPack.check(copy, limits: limits, installedStock: stock, installedRecipe: installedRecipeData)
            guard report.ok, let info = report.info else { throw Refused(problems: report.problems) }

            let existing = installedEntries().first { $0.id == info.id }
            if existing == nil, case .missing = ReelPack.kind(of: packsDir.appendingPathComponent(info.id).path) {} else if existing == nil {
                throw Refused(problems: ["Packs/\(info.id) is there but isn't a readable pack; remove it first"])
            }
            let covering = [existing, bundled[info.id]?.entry].compactMap { $0 }.max { $0.version < $1.version }
            if let covering, covering.version >= info.version { return .alreadyInstalled(covering) }

            let swapped = try merge(report.drawings.filter { $0.share == .stock }, from: copy, packID: info.id, work: work)

            let dest = packsDir.appendingPathComponent(info.id, isDirectory: true)
            do {
                try Self.rename(copy, dest, swap: existing != nil)
            } catch {
                // the old catalogue is in the work folder after the swap: put it back
                if swapped { try? Self.rename(work.appendingPathComponent("Catalogue"), catalogueDir, swap: true) }
                throw error
            }
            invalidateCache()
            let entry = Entry(id: info.id, version: info.version, title: info.title, lengths: info.lengths, url: dest, readInPlace: false)
            if let existing { return .updated(entry, from: existing.version) }
            return .installed(entry)
        }
    }

    // MARK: remove

    @discardableResult
    public func remove(_ id: String, savedReelUses: Set<String> = []) throws -> (kept: [String], dropped: [String]) {
        try withLock {
            let fm = FileManager.default
            let installed = ReelPack.isSlug(id) ? packsDir.appendingPathComponent(id, isDirectory: true) : nil
            guard let installed, case .folder = ReelPack.kind(of: installed.path) else {
                if bundled[id] != nil { throw Refused(problems: ["\(id) is bundled with Staged and can't be removed"]) }
                throw Refused(problems: ["\(id) is not installed"])
            }
            let own = Set(packStockIDs(installed))
            let work = workDir.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try fm.createDirectory(at: work, withIntermediateDirectories: false)
            defer { try? fm.removeItem(at: work) }
            let old = work.appendingPathComponent("old", isDirectory: true)
            try Self.rename(installed, old, swap: false)
            invalidateCache()
            let keep: Set<String>
            do {
                let held = holders()
                keep = Set(try readIndex().map(\.id).filter { !(held[$0] ?? []).isEmpty || savedReelUses.contains($0) })
                try rebuildCatalogue(keeping: keep, holders: held, work: work)
            } catch {
                try? Self.rename(old, installed, swap: false)   // put the pack back; nothing else has changed
                invalidateCache()
                throw error
            }
            let kept = own.filter { keep.contains($0) }
            return (kept.sorted(), own.subtracting(kept).sorted())
        }
    }

    // MARK: the catalogue

    func readIndex(at dir: URL? = nil) throws -> [IndexEntry] {
        let url = (dir ?? catalogueDir).appendingPathComponent("catalogue.json")
        let data = try Data(contentsOf: url)
        guard let list = Self.parseIndex(data) else { throw Refused(problems: ["Catalogue/catalogue.json is not a \(Self.indexFormat) index"]) }
        return list
    }

    static func parseIndex(_ data: Data) -> [IndexEntry]? {
        guard let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], top["format"] as? String == indexFormat,
              let list = top["drawings"] as? [Any] else { return nil }
        return list.compactMap { raw in
            guard let d = raw as? [String: Any], let id = d["id"] as? String, let sha = d["sha256"] as? String else { return nil }
            return IndexEntry(id: id, sha256: sha, packs: (d["packs"] as? [String]) ?? [])
        }
    }

    /// The index can't be read: a fresh `Catalogue/` is built from the stock of the installed packs and swapped in.
    /// (Bundled packs merge their stock afterwards.) The caller holds the lock.
    private func rebuildFromPacks() throws {
        let fm = FileManager.default
        let work = workDir.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let fresh = work.appendingPathComponent("Catalogue", isDirectory: true)
        try fm.createDirectory(at: fresh.appendingPathComponent("recipes", isDirectory: true), withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: work) }
        try writeIndex([], to: fresh)
        if case .missing = ReelPack.kind(of: catalogueDir.path) { try Self.rename(fresh, catalogueDir, swap: false) }
        else { try Self.rename(fresh, catalogueDir, swap: true) }
        for e in installedEntries() {
            let drawings = packCatalogue(e.url).filter(\.stock).compactMap { d -> ReelPack.Drawing? in
                let path = "catalogue/recipes/\(d.id).json"
                guard let sha = ReelPack.sha256(of: e.url.appendingPathComponent(path).path) else { return nil }
                return ReelPack.Drawing(id: d.id, share: .stock, sha256: sha, path: path)
            }
            do { try merge(drawings, from: e.url, packID: e.id) } catch is Refused { continue }
        }
    }

    func writeIndex(_ entries: [IndexEntry], to dir: URL) throws {
        let list: [[String: Any]] = entries.sorted { $0.id < $1.id }.map { ["id": $0.id, "sha256": $0.sha256, "packs": $0.packs.sorted()] }
        let data = try JSONSerialization.data(withJSONObject: ["format": Self.indexFormat, "drawings": list] as [String: Any],
                                              options: [.prettyPrinted, .sortedKeys])
        try data.write(to: dir.appendingPathComponent("catalogue.json"), options: .atomic)
    }

    /// The installed copy of a stock drawing, for the seats-only exception (PK2). Nil if the id isn't a safe path or isn't there.
    func installedRecipeData(_ id: String) -> Data? { Self.installedRecipe(root: root, id: id) }

    /// The same, read only, from a store folder (for `StageRender --check`).
    public static func installedRecipe(root: URL, id: String) -> Data? {
        guard isCataloguePath(id) else { return nil }
        return FileManager.default.contents(atPath: root.appendingPathComponent("Catalogue/recipes/\(id).json").path)
    }

    func installedStock() throws -> [String: String] {
        Dictionary(try readIndex().map { ($0.id, $0.sha256) }, uniquingKeysWith: { a, _ in a })
    }

    /// Adds a pack's stock drawings to the catalogue: builds the new `Catalogue` in a work folder and swaps it in.
    /// The caller holds the lock. Throws `Refused` for a stock id that is held with other contents.
    @discardableResult
    private func merge(_ drawings: [ReelPack.Drawing], from pack: URL, packID: String, work existingWork: URL? = nil) throws -> Bool {
        let fm = FileManager.default
        var index = Dictionary(try readIndex().map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        // a drawing whose installed copy is richer (PK2) needs no replacement, only the pack's name on it
        func relation(_ d: ReelPack.Drawing) -> ReelPack.StockRelation {
            guard let old = installedRecipeData(d.id), let new = FileManager.default.contents(atPath: pack.appendingPathComponent(d.path).path)
            else { return .differs }
            return ReelPack.stockRelation(installed: old, incoming: new)
        }
        let needs = drawings.contains { d in
            index[d.id].map { $0.sha256 != d.sha256 ? !($0.packs.contains(packID) && relation(d) == .installedRicher) : !$0.packs.contains(packID) } ?? true
        }
        if !needs { return false }
        let work = existingWork ?? workDir.appendingPathComponent(UUID().uuidString, isDirectory: true)
        if existingWork == nil { try fm.createDirectory(at: work, withIntermediateDirectories: false) }
        defer { if existingWork == nil { try? fm.removeItem(at: work) } }
        let new = work.appendingPathComponent("Catalogue", isDirectory: true)
        try fm.copyItem(at: catalogueDir, to: new)
        for d in drawings {
            var replace = false
            if let have = index[d.id], have.sha256 != d.sha256 {
                switch relation(d) {
                case .differs:
                    throw Refused(problems: ["the stock drawing \(d.id) is already installed with different contents; a changed drawing needs a new id"])
                case .installedRicher:
                    var e = have
                    if !e.packs.contains(packID) { e.packs.append(packID) }
                    index[d.id] = e
                    continue
                case .incomingAdds:
                    replace = true
                    index[d.id] = IndexEntry(id: d.id, sha256: d.sha256, packs: have.packs)
                }
            }
            let dest = new.appendingPathComponent("recipes/\(d.id).json")
            if case .missing = ReelPack.kind(of: dest.path) {
                try fm.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
                try fm.copyItem(at: pack.appendingPathComponent(d.path), to: dest)
            } else if replace || ReelPack.sha256(of: dest.path) != d.sha256 {
                try fm.removeItem(at: dest)    // a stray file the index doesn't know
                try fm.copyItem(at: pack.appendingPathComponent(d.path), to: dest)
            }
            var e = index[d.id] ?? IndexEntry(id: d.id, sha256: d.sha256, packs: [])
            if !e.packs.contains(packID) { e.packs.append(packID) }
            index[d.id] = e
        }
        try writeIndex(Array(index.values), to: new)
        try Self.rename(new, catalogueDir, swap: true)
        return true
    }

    /// New `Catalogue` with only the drawings in `keep`, swapped in. The caller holds the lock.
    private func rebuildCatalogue(keeping keep: Set<String>, holders: [String: Set<String>], work: URL) throws {
        let fm = FileManager.default
        let new = work.appendingPathComponent("Catalogue", isDirectory: true)
        try fm.copyItem(at: catalogueDir, to: new)
        let entries = try readIndex(at: new).filter { keep.contains($0.id) }.map {
            IndexEntry(id: $0.id, sha256: $0.sha256, packs: Array(holders[$0.id] ?? []))
        }
        // recipe files nobody lists (the dropped ones, and any strays) go
        let recipes = new.appendingPathComponent("recipes", isDirectory: true)
        var folders: [String] = []
        for rel in fm.enumerator(atPath: recipes.path)?.allObjects as? [String] ?? [] {
            let full = recipes.path + "/" + rel
            if case .folder = ReelPack.kind(of: full) { folders.append(full); continue }
            if rel.hasSuffix(".json"), keep.contains(String(rel.dropLast(".json".count))) { continue }
            try fm.removeItem(atPath: full)
        }
        for f in folders.sorted(by: { $0.count > $1.count }) where ((try? fm.contentsOfDirectory(atPath: f)) ?? ["x"]).isEmpty {
            try fm.removeItem(atPath: f)
        }
        try writeIndex(entries, to: new)
        try Self.rename(new, catalogueDir, swap: true)
    }

    // MARK: what the packs hold

    private func installedEntries() -> [Entry] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: packsDir.path)) ?? []
        return names.sorted().compactMap { name in
            let url = packsDir.appendingPathComponent(name, isDirectory: true)
            guard ReelPack.isSlug(name), case .folder = ReelPack.kind(of: url.path), let i = ReelPack.readInfo(url), i.id == name else { return nil }
            return Entry(id: i.id, version: i.version, title: i.title, lengths: i.lengths, url: url, readInPlace: false)
        }
    }

    /// Ids and shares of the drawings a pack's catalogue.json lists.
    private func packCatalogue(_ pack: URL) -> [(id: String, stock: Bool)] {
        let path = pack.appendingPathComponent("catalogue/catalogue.json").path
        guard case .file(let size) = ReelPack.kind(of: path), size <= limits.maxSmallFileBytes,
              let data = FileManager.default.contents(atPath: path),
              let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let prods = top["productions"] as? [Any] else { return [] }
        var out: [(String, Bool)] = []
        for g in prods {
            for d in ((g as? [String: Any])?["drawings"] as? [Any]) ?? [] {
                guard let d = d as? [String: Any], let r = d["recipe"] as? String, r.hasPrefix("recipes/"), r.hasSuffix(".json") else { continue }
                let id = String(r.dropFirst("recipes/".count).dropLast(".json".count))
                if isCataloguePath(id) { out.append((id, d["share"] as? String == "stock")) }
            }
        }
        return out
    }

    private func packDrawingIDs(_ pack: URL) -> Set<String> {
        cacheLock.lock(); defer { cacheLock.unlock() }
        if let c = listCache[pack.path] { return c }
        let ids = Set(packCatalogue(pack).map(\.id))
        listCache[pack.path] = ids
        return ids
    }

    private func invalidateCache() { cacheLock.lock(); listCache = [:]; cacheLock.unlock() }

    private func packStockIDs(_ pack: URL) -> [String] { packCatalogue(pack).filter(\.stock).map(\.id) }

    /// Stock id to the packs (installed and bundled) that hold it.
    private func holders() -> [String: Set<String>] {
        var out: [String: Set<String>] = [:]
        for e in installedEntries() { for id in packStockIDs(e.url) { out[id, default: []].insert(e.id) } }
        for (id, b) in bundled { for d in b.drawings where d.share == .stock { out[d.id, default: []].insert(id) } }
        return out
    }

    // MARK: the lock and the renames

    @discardableResult
    private func withLock<T>(_ body: () throws -> T) throws -> T {
        let fd = open(lockURL.path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        defer { flock(fd, LOCK_UN); close(fd) }
        while flock(fd, LOCK_EX) != 0 {
            if errno != EINTR { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        }
        return try body()
    }

    /// One atomic step: swap two folders, or move one to a name that is free.
    static func rename(_ from: URL, _ to: URL, swap: Bool) throws {
        let flags = UInt32(swap ? RENAME_SWAP : RENAME_EXCL)
        if renamex_np(from.path, to.path, flags) != 0 {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }

    // MARK: copying in, without following links

    /// Copies a folder without following links: every folder is opened with O_NOFOLLOW and listed through its
    /// descriptor, every file is opened with O_NOFOLLOW and written out by reading, so a name swapped for a link
    /// while copying is refused, not followed.
    struct Copier {
        let limits: ReelPack.Limits
        var problems = ReelPack.Problems()
        var entries = 0, bytes = 0
        var stopped = false

        init(limits: ReelPack.Limits) { self.limits = limits }

        static func fail() -> POSIXError { POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }

        mutating func copyFolder(_ src: String, to dst: String) throws {
            try FileManager.default.createDirectory(atPath: dst, withIntermediateDirectories: true)
            let fd = open(src, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            guard fd >= 0 else { throw Self.fail() }
            try copyDir(fd, dst, rel: "", depth: 0)
        }

        /// Takes over (and closes) the descriptor.
        private mutating func copyDir(_ fd: Int32, _ dst: String, rel: String, depth: Int) throws {
            guard let dp = fdopendir(fd) else { let e = Self.fail(); close(fd); throw e }
            defer { closedir(dp) }
            let dfd = dirfd(dp)
            var names: [String] = []
            while let ent = readdir(dp) {
                let name = withUnsafePointer(to: &ent.pointee.d_name) {
                    $0.withMemoryRebound(to: CChar.self, capacity: Int(ent.pointee.d_namlen) + 1) { String(cString: $0) }
                }
                if name != "." && name != ".." { names.append(name) }
            }
            for name in names.sorted() {
                if stopped { return }
                let r = rel.isEmpty ? name : rel + "/" + name
                let d = dst + "/" + name
                var st = stat()
                guard fstatat(dfd, name, &st, AT_SYMLINK_NOFOLLOW) == 0 else { problems.add("\(r): cannot be read"); continue }
                let mode = st.st_mode & S_IFMT
                if name == ".DS_Store", mode == S_IFREG { continue }
                if mode == S_IFLNK { problems.add("\(r): is a symlink"); continue }
                if mode != S_IFREG && mode != S_IFDIR { problems.add("\(r): is not a plain file"); continue }
                entries += 1
                if entries > limits.maxFiles {
                    problems.add("the pack has \(entries) files and folders; the limit is \(limits.maxFiles)"); stopped = true; return
                }
                if mode == S_IFDIR {
                    if depth + 1 > ReelPack.maxDepth { problems.add("\(r): is nested too deeply"); continue }
                    let sub = openat(dfd, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
                    guard sub >= 0 else { problems.add(errno == ELOOP ? "\(r): is a symlink" : "\(r): cannot be read"); continue }
                    try FileManager.default.createDirectory(atPath: d, withIntermediateDirectories: false)
                    try copyDir(sub, d, rel: r, depth: depth + 1)
                } else {
                    try copyFile(dfd, name, to: d, rel: r)
                }
            }
        }

        private mutating func copyFile(_ dfd: Int32, _ name: String, to dst: String, rel: String) throws {
            let src = openat(dfd, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
            guard src >= 0 else { problems.add(errno == ELOOP ? "\(rel): is a symlink" : "\(rel): cannot be read"); return }
            defer { close(src) }
            var st = stat()
            guard fstat(src, &st) == 0, st.st_mode & S_IFMT == S_IFREG else { problems.add("\(rel): is not a plain file"); return }
            let out = open(dst, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o644)
            guard out >= 0 else { throw Self.fail() }
            defer { close(out) }
            var buf = [UInt8](repeating: 0, count: 1 << 20)
            while true {
                let n = read(src, &buf, buf.count)
                if n < 0 { throw Self.fail() }
                if n == 0 { break }
                bytes += n
                if bytes > limits.maxPackBytes {
                    problems.add("the pack is over \(limits.maxPackBytes) bytes; the limit is \(limits.maxPackBytes)"); stopped = true; return
                }
                var off = 0
                while off < n {
                    let w = buf.withUnsafeBytes { write(out, $0.baseAddress! + off, n - off) }
                    if w < 0 { throw Self.fail() }
                    off += w
                }
            }
        }
    }
}
