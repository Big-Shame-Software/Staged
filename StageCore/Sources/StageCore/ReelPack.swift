import CryptoKit
import Foundation

// A reel pack (`reel-pack/1`, FORMAT-2 section 13): a folder holding `pack.json`, `reels/*.reel`, a `catalogue/` of the
// drawings those reels use, `cover.png` and a `MANIFEST.json` of SHA-256 sums. `ReelPack.check` is the one set of
// checks (13.5) that `--check`, install and bundled packs all run. It only reads: nothing here writes, and nothing
// follows a link, so a hostile pack can't make it read a file outside the pack. No input traps.

public enum ReelPack {
    public static let format = "reel-pack/1"
    public static let manifestFormat = "reel-pack-manifest/1"
    public static let catalogueFormat = "house-catalogue/1"
    public static let lengthNames = ["trailer", "summary", "abridged", "full"]
    static let topKeys = ["format", "id", "version", "title", "credit", "licence", "needs", "lengths"]
    static let lengthKeys = ["length", "reel", "seconds", "spoilers"]
    static let maxDepth = 40

    public struct Limits {
        public var maxPackBytes = 200_000_000
        public var maxFiles = 5_000
        public var maxReelBytes = HouseReel.maxBytes
        public var maxDrawingBytes = HouseRecipe.maxBytes
        /// pack.json, MANIFEST.json, catalogue.json and cover.png.
        public var maxSmallFileBytes = 5_000_000
        public init(maxPackBytes: Int = 200_000_000, maxFiles: Int = 5_000, maxReelBytes: Int = HouseReel.maxBytes,
                    maxDrawingBytes: Int = HouseRecipe.maxBytes, maxSmallFileBytes: Int = 5_000_000) {
            self.maxPackBytes = maxPackBytes; self.maxFiles = maxFiles; self.maxReelBytes = maxReelBytes
            self.maxDrawingBytes = maxDrawingBytes; self.maxSmallFileBytes = maxSmallFileBytes
        }
        public static let standard = Limits()
    }

    public struct Length: Equatable {
        public let length: String
        /// Relative to the pack.
        public let reel: String
        public let seconds: Double
        public let spoilers: Bool
    }

    public struct Info: Equatable {
        public let id: String
        public let version: Int
        public let title: String
        public let credit: String
        public let licence: String?
        public let needs: String
        public let lengths: [Length]
    }

    public enum Share: String { case stock, specific }

    public struct Drawing: Equatable {
        public let id: String
        public let share: Share
        public let sha256: String
        /// Relative to the pack.
        public let path: String
    }

    public struct Report {
        public var problems: [String] = []
        public var notes: [String] = []
        public var info: Info?
        public var drawings: [Drawing] = []
        public var ok: Bool { problems.isEmpty }
        public init() {}
    }

    // MARK: problems

    /// Each problem once; the list stops at `HouseReel.maxProblems`, and `final` says how many more there were.
    struct Problems {
        var list: [String] = []
        var seen = Set<String>()
        var extra = 0
        var isEmpty: Bool { list.isEmpty }
        mutating func add(_ s: String) {
            guard seen.insert(s).inserted else { return }
            if list.count < HouseReel.maxProblems { list.append(s) } else { extra += 1 }
        }
        var final: [String] { extra > 0 ? list + ["and \(extra) more problem(s)"] : list }
    }

    // MARK: the file system, without following links

    enum Kind { case file(Int), folder, link, other, missing }

    static func kind(of path: String) -> Kind {
        var st = stat()
        guard lstat(path, &st) == 0 else { return .missing }
        switch st.st_mode & S_IFMT {
        case S_IFREG: return .file(Int(st.st_size))
        case S_IFDIR: return .folder
        case S_IFLNK: return .link
        default: return .other
        }
    }

    static func validName(_ n: String) -> Bool {
        !n.isEmpty && !n.hasPrefix(".") && n.unicodeScalars.allSatisfy {
            ($0.value >= 97 && $0.value <= 122) || ($0.value >= 65 && $0.value <= 90) || ($0.value >= 48 && $0.value <= 57)
                || $0 == "." || $0 == "-" || $0 == "_"
        }
    }

    public static func isSlug(_ s: String) -> Bool {
        guard (1...64).contains(s.utf8.count), !s.hasPrefix("-"), !s.hasSuffix("-") else { return false }
        return s.unicodeScalars.allSatisfy { ($0.value >= 97 && $0.value <= 122) || ($0.value >= 48 && $0.value <= 57) || $0 == "-" }
    }

    /// The path with `.` and `..` worked out, or nil if it is not relative or climbs out of the folder.
    static func inside(_ path: String) -> String? {
        guard !path.isEmpty, !path.hasPrefix("/") else { return nil }
        var stack: [Substring] = []
        for c in path.split(separator: "/", omittingEmptySubsequences: true) {
            if c == "." { continue }
            if c == ".." { if stack.popLast() == nil { return nil } } else { stack.append(c) }
        }
        return stack.isEmpty ? nil : stack.joined(separator: "/")
    }

    /// SHA-256 as hex, streamed in blocks.
    static func sha256(of path: String) -> String? {
        guard let h = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? h.close() }
        var hasher = SHA256()
        while true {
            let block: Data?
            do { block = try h.read(upToCount: 1 << 20) } catch { return nil }
            guard let d = block, !d.isEmpty else { break }   // nil or empty: the end of the file
            hasher.update(data: d)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    struct Walk {
        var files: [String: Int] = [:]
        var fileCount = 0
        var entries = 0
        var bytes = 0
    }

    /// Every folder and plain file of the pack, by lstat. Links and other things are problems and are never entered.
    static func walk(_ root: String, _ limits: Limits, _ p: inout Problems) -> Walk {
        var w = Walk()
        var stack: [(rel: String, depth: Int)] = [("", 0)]
        var capped = false
        while let (rel, depth) = stack.popLast(), !capped {
            let dir = rel.isEmpty ? root : root + "/" + rel
            guard let names = try? FileManager.default.contentsOfDirectory(atPath: dir) else {
                p.add("\(rel.isEmpty ? "the pack" : rel): cannot be read"); continue
            }
            for name in names.sorted() {
                let r = rel.isEmpty ? name : rel + "/" + name
                let k = kind(of: root + "/" + r)
                if name == ".DS_Store", case .file = k { continue }
                w.entries += 1
                if w.entries > limits.maxFiles {
                    p.add("the pack has \(w.entries) files and folders; the limit is \(limits.maxFiles)")
                    capped = true
                    break
                }
                guard validName(name) else {
                    p.add("\(r): the name may use only letters, digits, . - and _, and may not start with a dot"); continue
                }
                switch k {
                case .link: p.add("\(r): is a symlink")
                case .other: p.add("\(r): is not a plain file")
                case .missing: p.add("\(r): cannot be read")
                case .folder:
                    if depth + 1 > maxDepth { p.add("\(r): is nested too deeply") } else { stack.append((r, depth + 1)) }
                case .file(let size):
                    w.fileCount += 1
                    w.bytes += size
                    w.files[r] = size
                }
            }
        }
        if w.bytes > limits.maxPackBytes { p.add("the pack is \(w.bytes) bytes; the limit is \(limits.maxPackBytes)") }
        return w
    }

    // MARK: JSON helpers

    static func isBool(_ v: Any?) -> Bool { (v as? NSNumber).map { CFGetTypeID($0) == CFBooleanGetTypeID() } ?? false }

    static func int(_ v: Any?) -> Int? {
        guard let n = v as? NSNumber, !isBool(n), !CFNumberIsFloatType(n),
              n.compare(NSNumber(value: Int64.max)) != .orderedDescending,
              n.compare(NSNumber(value: Int64.min)) != .orderedAscending else { return nil }
        return Int(exactly: n.int64Value)
    }

    static func readSmall(_ pack: String, _ rel: String, _ w: Walk, _ limits: Limits, _ p: inout Problems) -> Any? {
        guard let size = w.files[rel] else { p.add("\(rel) is missing"); return nil }
        guard size <= limits.maxSmallFileBytes else {
            p.add("\(rel): \(size) bytes; the limit is \(limits.maxSmallFileBytes)"); return nil
        }
        guard let data = FileManager.default.contents(atPath: pack + "/" + rel),
              let obj = try? JSONSerialization.jsonObject(with: data) else { p.add("\(rel) is not valid JSON"); return nil }
        return obj
    }

    // MARK: pack.json

    /// pack.json read and checked. `info` is set when there are no problems; `id` and `lengths` are what could be read
    /// even when there are some, so later checks can go on.
    struct Parsed {
        var info: Info?
        var id: String?
        var lengths: [Length] = []
        var problems: [String] = []
    }

    static func parsePackJSON(_ obj: Any?) -> Parsed {
        var out = Parsed()
        var bad: [String] = []
        guard let top = obj as? [String: Any] else { out.problems = ["pack.json must be a block of fields"]; return out }
        for k in top.keys.sorted() where !topKeys.contains(k) { bad.append("pack.json: the field \"\(k)\" is not used") }
        if top["format"] as? String != format { bad.append("pack.json: format must be \"\(format)\"") }
        var id: String?
        if let s = top["id"] as? String, isSlug(s) {
            if s == "stock" || s == "house" { bad.append("pack.json: the id \"\(s)\" is reserved") } else { id = s }
        } else { bad.append("pack.json: id must be a lower-case slug (letters, digits and hyphens, up to 64)") }
        var version: Int?
        if let v = int(top["version"]), v >= 1 { version = v } else { bad.append("pack.json: version must be a whole number, 1 or more") }
        var title: String?
        if let s = top["title"] as? String, !s.isEmpty { title = s } else { bad.append("pack.json: title must be text") }
        var credit: String?
        if let s = top["credit"] as? String { credit = s } else { bad.append("pack.json: credit must be text") }
        var licence: String?
        if let l = top["licence"], !(l is NSNull) {
            if let s = l as? String { licence = s } else { bad.append("pack.json: licence must be text or null") }
        }
        var needs: String?
        if let s = top["needs"] as? String, !s.isEmpty,
           s.split(separator: ".", omittingEmptySubsequences: false).allSatisfy({ !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }) {
            needs = s
        } else { bad.append("pack.json: needs must be a version such as \"1.0\" (digits and dots)") }

        var lengths: [Length] = []
        var lengthsOK = true
        if let list = top["lengths"] as? [Any], (1...4).contains(list.count) {
            var last = -1
            var seen = Set<String>()
            for (i, raw) in list.enumerated() {
                guard let d = raw as? [String: Any] else { bad.append("pack.json: lengths[\(i)] must be a block of fields"); lengthsOK = false; continue }
                for k in d.keys.sorted() where !lengthKeys.contains(k) { bad.append("pack.json: lengths[\(i)] has the field \"\(k)\", which is not used"); lengthsOK = false }
                guard let name = d["length"] as? String, let at = lengthNames.firstIndex(of: name) else {
                    bad.append("pack.json: lengths[\(i)]: length must be one of trailer, summary, abridged, full"); lengthsOK = false; continue
                }
                if !seen.insert(name).inserted { bad.append("pack.json: the length \"\(name)\" is listed twice"); lengthsOK = false }
                else if at < last { bad.append("pack.json: the lengths must be in the order trailer, summary, abridged, full"); lengthsOK = false }
                last = max(last, at)
                var reel: String?
                if let r = d["reel"] as? String {
                    if !r.hasSuffix(".reel") { bad.append("the \(name)'s reel \"\(r)\" must be a relative path ending in .reel"); lengthsOK = false }
                    else if let n = inside(r) {
                        if n == "reels/\(name).reel" { reel = n }
                        else { bad.append("the \(name)'s reel must be \"reels/\(name).reel\""); lengthsOK = false }
                    }
                    else { bad.append("the \(name)'s reel \"\(r)\" leaves the pack"); lengthsOK = false }
                } else { bad.append("pack.json: lengths[\(i)]: reel must be a path"); lengthsOK = false }
                var seconds: Double?
                if let n = d["seconds"] as? NSNumber, !isBool(n), n.doubleValue.isFinite, n.doubleValue > 0 { seconds = n.doubleValue }
                else { bad.append("pack.json: the \(name)'s seconds must be a number above 0"); lengthsOK = false }
                var spoilers: Bool?
                if isBool(d["spoilers"]), let n = d["spoilers"] as? NSNumber { spoilers = n.boolValue }
                else { bad.append("pack.json: the \(name)'s spoilers must be true or false"); lengthsOK = false }
                if name == "trailer", spoilers != false { bad.append("the trailer must be spoiler-free (\"spoilers\": false)"); lengthsOK = false }
                if let reel, let seconds, let spoilers { lengths.append(Length(length: name, reel: reel, seconds: seconds, spoilers: spoilers)) }
                else { lengthsOK = false }
            }
        } else { bad.append("pack.json: lengths must be a list of one to four lengths"); lengthsOK = false }

        out.id = id
        out.lengths = lengths
        out.problems = bad
        if bad.isEmpty, lengthsOK, let id, let version, let title, let credit, let needs {
            out.info = Info(id: id, version: version, title: title, credit: credit, licence: licence, needs: needs, lengths: lengths)
        }
        return out
    }

    /// The pack's `pack.json` as Info, for a pack already checked (nil if it can't be read).
    static func readInfo(_ pack: URL) -> Info? {
        let path = pack.appendingPathComponent("pack.json").path
        guard case .file(let size) = kind(of: path), size <= Limits.standard.maxSmallFileBytes,
              let data = FileManager.default.contents(atPath: path),
              let obj = try? JSONSerialization.jsonObject(with: data) else { return nil }
        return parsePackJSON(obj).info
    }

    // MARK: the checks

    /// The top-level recipe blocks a stock drawing may gain without getting a new id (PK2, D-0102). Exactly this list:
    /// nothing reads it from a pack or from the format.
    public static let additiveStockBlocks: [String] = ["seats"]

    /// How a pack's copy of a stock drawing relates to the installed copy when their hashes differ.
    public enum StockRelation: Equatable {
        /// The pack's copy has the additive blocks and the installed one has none: the pack's copy replaces it.
        case incomingAdds
        /// The installed copy has them and the pack's has none: the installed copy stays.
        case installedRicher
        /// Anything else: refused (D-0042).
        case differs
    }

    /// Whether a recipe really has an additive block: a value that is neither null nor an empty array or object.
    /// A null or empty one counts as absent.
    static func hasAdditiveBlock(_ o: [String: Any]) -> Bool {
        additiveStockBlocks.contains { key in
            guard let v = o[key], !(v is NSNull) else { return false }
            if let a = v as? [Any] { return !a.isEmpty }
            if let d = v as? [String: Any] { return !d.isEmpty }
            return true
        }
    }

    /// JSON value equality that keeps `true` and `false` apart from 1 and 0 (NSDictionary's `isEqual` doesn't). Numbers
    /// compare by value, so 50 equals 50.0; strings and null exactly; arrays in order; objects by key.
    static func sameJSON(_ a: Any, _ b: Any) -> Bool {
        switch (a, b) {
        case (is NSNull, is NSNull): return true
        case let (x as NSNumber, y as NSNumber):
            let xb = CFGetTypeID(x) == CFBooleanGetTypeID(), yb = CFGetTypeID(y) == CFBooleanGetTypeID()
            return xb == yb && x.isEqual(to: y)
        case let (x as String, y as String): return x == y
        case let (x as [Any], y as [Any]): return x.count == y.count && zip(x, y).allSatisfy { sameJSON($0, $1) }
        case let (x as [String: Any], y as [String: Any]):
            return x.count == y.count && x.allSatisfy { k, v in y[k].map { sameJSON(v, $0) } ?? false }
        default: return false
        }
    }

    /// Compares two recipes as JSON values with `additiveStockBlocks` removed from the top level (see `sameJSON`). If
    /// what is left differs in any way, or the additive blocks are not "one side has them, the other has none", it is
    /// `.differs`.
    public static func stockRelation(installed: Data, incoming: Data) -> StockRelation {
        guard let a = (try? JSONSerialization.jsonObject(with: installed)) as? [String: Any],
              let b = (try? JSONSerialization.jsonObject(with: incoming)) as? [String: Any] else { return .differs }
        func stripped(_ o: [String: Any]) -> [String: Any] { o.filter { !additiveStockBlocks.contains($0.key) } }
        guard sameJSON(stripped(a), stripped(b)) else { return .differs }
        switch (hasAdditiveBlock(a), hasAdditiveBlock(b)) {
        case (false, true): return .incomingAdds
        case (true, false): return .installedRicher
        default: return .differs
        }
    }

    public static func check(_ pack: URL, limits: Limits = .standard, installedStock: [String: String] = [:],
                             installedRecipe: (String) -> Data? = { _ in nil }) -> Report {
        var p = Problems()
        var report = Report()
        func done() -> Report { report.problems = p.final; return report }
        let root = pack.standardizedFileURL.path
        switch kind(of: root) {
        case .folder: break
        case .link: p.add("the pack is a symlink"); return done()
        case .missing: p.add("the pack is not there"); return done()
        default: p.add("the pack is not a folder"); return done()
        }

        // 1. the walk
        let w = walk(root, limits, &p)
        if !p.isEmpty { return done() }
        var hashes: [String: String] = [:]
        for rel in w.files.keys.sorted() where rel != "MANIFEST.json" {
            if let h = sha256(of: root + "/" + rel) { hashes[rel] = h } else { p.add("\(rel): cannot be read") }
        }
        if !p.isEmpty { return done() }

        // 2. pack.json
        var parsed = Parsed()
        if let obj = readSmall(root, "pack.json", w, limits, &p) {
            parsed = parsePackJSON(obj)
            for s in parsed.problems { p.add(s) }
        }
        report.info = parsed.info

        // 3. the manifest
        checkManifest(root, w, hashes, limits, &p)
        guard let packID = parsed.id else { return done() }

        // 4. the catalogue
        let cat = checkCatalogue(root, packID, w, hashes, limits, installedStock, installedRecipe, &p)
        report.drawings = cat.drawings

        // 5. the reels
        checkReels(root, parsed.lengths, w, limits, cat.ids, &p, &report.notes)

        // 6. the cover
        checkCover(root, w, limits, &p)
        return done()
    }

    static func checkManifest(_ root: String, _ w: Walk, _ hashes: [String: String], _ limits: Limits, _ p: inout Problems) {
        guard let obj = readSmall(root, "MANIFEST.json", w, limits, &p) else { return }
        guard let top = obj as? [String: Any], top["format"] as? String == manifestFormat,
              let files = top["files"] as? [String: Any] else {
            p.add("MANIFEST.json must be {\"format\": \"\(manifestFormat)\", \"files\": {…}}"); return
        }
        var listed = Set<String>()
        for (key, value) in files.sorted(by: { $0.key < $1.key }) {
            guard let rel = inside(key), rel == key else { p.add("MANIFEST.json: \"\(key)\" is not a path inside the pack"); continue }
            if key == "MANIFEST.json" { p.add("MANIFEST.json must not list itself"); continue }
            listed.insert(key)
            guard w.files[key] != nil else { p.add("MANIFEST.json lists \(key), which is not in the pack"); continue }
            guard let want = value as? String, want.lowercased() == hashes[key] else { p.add("\(key): does not match MANIFEST.json"); continue }
        }
        for rel in w.files.keys.sorted() where rel != "MANIFEST.json" && !listed.contains(rel) {
            p.add("\(rel): is not in MANIFEST.json")
        }
    }

    static func checkCatalogue(_ root: String, _ packID: String, _ w: Walk, _ hashes: [String: String], _ limits: Limits,
                               _ installedStock: [String: String], _ installedRecipe: (String) -> Data?,
                               _ p: inout Problems) -> (drawings: [Drawing], ids: Set<String>?) {
        guard let obj = readSmall(root, "catalogue/catalogue.json", w, limits, &p) else { return ([], nil) }
        guard let top = obj as? [String: Any], top["format"] as? String == catalogueFormat,
              let productions = top["productions"] as? [Any] else {
            p.add("catalogue/catalogue.json must be a \(catalogueFormat) catalogue"); return ([], nil)
        }
        var drawings: [Drawing] = []
        var ids = Set<String>()
        var listedPaths = Set<String>()
        for prod in productions {
            guard let g = prod as? [String: Any], let list = g["drawings"] as? [Any] else {
                p.add("catalogue/catalogue.json: a production has no drawings list"); continue
            }
            for raw in list {
                guard let d = raw as? [String: Any], let recipe = d["recipe"] as? String else {
                    p.add("catalogue/catalogue.json: a drawing has no recipe path"); continue
                }
                guard recipe.hasPrefix("recipes/"), recipe.hasSuffix(".json"),
                      case let id = String(recipe.dropFirst("recipes/".count).dropLast(".json".count)), isCataloguePath(id) else {
                    p.add("catalogue/catalogue.json: the recipe \"\(recipe)\" is not recipes/<production>/<source>/<name>.json"); continue
                }
                guard ids.insert(id).inserted else { p.add("the drawing \(id) is listed twice in catalogue.json"); continue }
                var share = Share.specific
                if let s = d["share"] {
                    if let str = s as? String, let v = Share(rawValue: str) { share = v }
                    else { p.add("the drawing \(id): share must be \"stock\" or \"specific\""); continue }
                }
                let rel = "catalogue/" + recipe
                listedPaths.insert(rel)
                if share == .stock {
                    if !(id.hasPrefix("stock/") || id.hasPrefix("house/")) { p.add("the stock drawing \(id) must be under stock/ or house/") }
                } else if !id.hasPrefix(packID + "/") { p.add("the drawing \(id) must be under \(packID)/") }
                guard let size = w.files[rel] else { p.add("\(rel) is listed in catalogue.json but is not in the pack"); continue }
                guard size <= limits.maxDrawingBytes else {
                    p.add("\(rel): \(size) bytes; the limit for a drawing is \(limits.maxDrawingBytes)"); continue
                }
                guard let data = FileManager.default.contents(atPath: root + "/" + rel) else { p.add("\(rel): cannot be read"); continue }
                var licensed = d["licence"].map { !($0 is NSNull) } ?? false
                do {
                    let r = try HouseRecipe(data: data)
                    if r.licence != nil { licensed = true }
                } catch { p.add("\(rel): \(error)"); continue }
                let sha = hashes[rel] ?? ""
                if share == .stock {
                    if licensed { p.add("the stock drawing \(id) carries a licence; stock is free of licences") }
                    if let have = installedStock[id], have != sha,
                       !(installedRecipe(id).map { stockRelation(installed: $0, incoming: data) != .differs } ?? false) {
                        p.add("the stock drawing \(id) is already installed with different contents; a changed drawing needs a new id")
                    }
                }
                drawings.append(Drawing(id: id, share: share, sha256: sha, path: rel))
            }
        }
        for rel in w.files.keys.sorted() where rel.hasPrefix("catalogue/recipes/") && !listedPaths.contains(rel) {
            p.add("\(rel): is not listed in catalogue.json")
        }
        return (drawings.sorted { $0.id < $1.id }, ids)
    }

    /// Every `use` of a reel: pieces, actors and what the actors hold.
    static func uses(of reel: [String: Any]) -> [String] {
        var out: [String] = []
        for scene in (reel["scenes"] as? [Any]) ?? [] {
            guard let s = scene as? [String: Any] else { continue }
            for piece in (s["pieces"] as? [Any]) ?? [] {
                if let d = piece as? [String: Any] {
                    if let u = d["use"] as? String { out.append(u) }
                    if let u = (d["holds"] as? [String: Any])?["use"] as? String { out.append(u) }
                }
            }
            for (_, actor) in (s["actors"] as? [String: Any] ?? [:]).sorted(by: { $0.key < $1.key }) {
                if let d = actor as? [String: Any] {
                    if let u = d["use"] as? String { out.append(u) }
                    if let u = (d["holds"] as? [String: Any])?["use"] as? String { out.append(u) }
                }
            }
        }
        return out
    }

    static func checkReels(_ root: String, _ lengths: [Length], _ w: Walk, _ limits: Limits, _ ids: Set<String>?,
                           _ p: inout Problems, _ notes: inout [String]) {
        var noteSet = Set<String>()
        for l in lengths {
            let rel = l.reel
            guard let size = w.files[rel] else { p.add("\(rel) is missing"); continue }
            guard size <= limits.maxReelBytes else { p.add("\(rel): \(size) bytes; the limit for a reel is \(limits.maxReelBytes)"); continue }
            let path = root + "/" + rel
            guard HouseReel.peekIsHouseReel(path), let data = FileManager.default.contents(atPath: path),
                  let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                p.add("\(rel): is not a house reel (staging/2 with a framed place)"); continue
            }
            if top["catalogue"] as? String != "../catalogue" { p.add("\(rel): catalogue must be \"../catalogue\"") }
            if let ids {
                for u in uses(of: top) where !ids.contains(u) { p.add("\(rel) uses \(u), which is not in the pack") }
            }
            let c = HouseReel.check(path)
            for s in c.problems { p.add("\(rel): \(s)") }
            for s in c.notes + c.fallbacks {
                let n = "\(rel): \(s)"
                if notes.count < HouseReel.maxProblems, noteSet.insert(n).inserted { notes.append(n) }
            }
        }
    }

    static func checkCover(_ root: String, _ w: Walk, _ limits: Limits, _ p: inout Problems) {
        guard let size = w.files["cover.png"] else { p.add("cover.png is missing"); return }
        guard size <= limits.maxSmallFileBytes else { p.add("cover.png: \(size) bytes; the limit is \(limits.maxSmallFileBytes)"); return }
        guard let h = FileHandle(forReadingAtPath: root + "/cover.png") else { p.add("cover.png: cannot be read"); return }
        defer { try? h.close() }
        let head = (try? h.read(upToCount: 24)) ?? Data()
        let sig: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
        guard size >= 24, head.count == 24, Array(head.prefix(8)) == sig, Array(head[12..<16]) == Array("IHDR".utf8) else {
            p.add("cover.png: is not a PNG picture"); return
        }
        let width = head[16..<20].reduce(0) { $0 << 8 | Int($1) }
        if width != 1280 { p.add("cover.png: is \(width) wide; it must be 1280") }
    }
}
