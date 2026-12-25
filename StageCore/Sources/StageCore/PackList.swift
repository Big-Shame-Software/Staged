import Foundation

// The download list (P4): a `packs.json` (`pack-list/1`) that names the reel packs on offer. It is untrusted data: it is
// read whole under a size cap, every field is checked, and any problem refuses the whole list. The list carries no
// signature; what protects the owner is that each entry's size and SHA-256 are checked on the download, the archive is
// inspected before it is unpacked, and `PackStore.install` reruns every pack check (see PackDownload.swift).

public struct PackList: Equatable {
    public static let format = "pack-list/1"
    public static let maxBytes = 1_000_000
    public static let maxEntries = 500
    public static let officialURL = URL(string: "https://github.com/Big-Shame-Software/Staged/releases/download/packs/packs.json")!

    public struct LengthTime: Equatable {
        public let length: String
        public let seconds: Double
    }

    public struct Entry: Equatable, Identifiable {
        public let id: String
        public let version: Int
        public let title: String
        public let size: Int
        public let sha256: String
        public let url: URL
        public let needs: String?
        public let credit: String?
        public let lengths: [LengthTime]
        public let note: String?
    }

    public struct Refused: Error, Equatable {
        public let problems: [String]
    }

    public let entries: [Entry]

    // MARK: urls

    static let localHosts = ["localhost", "127.0.0.1", "::1", "[::1]"]

    /// https to github.com or a host ending .githubusercontent.com, on the default port. The one host rule, for
    /// entry urls in Release and for redirects.
    static func isGitHubURL(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https",
              let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
              comps.user == nil, comps.password == nil,
              comps.port == nil || comps.port == 443,
              let host = comps.host?.lowercased(), !host.isEmpty else { return false }
        return host == "github.com" || host.hasSuffix(".githubusercontent.com")
    }

    /// In Release (`allowLocal` false): https to GitHub only. With `allowLocal` (Debug only) also any https host,
    /// `file:`, and http to this Mac (localhost, 127.0.0.1, ::1).
    public static func isAllowed(_ url: URL, allowLocal: Bool) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }
        if scheme == "file" { return allowLocal && url.isFileURL && !url.path.isEmpty }
        if !allowLocal { return isGitHubURL(url) }
        guard scheme == "https" || scheme == "http",
              let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
              comps.user == nil, comps.password == nil,
              let host = comps.host?.lowercased(), !host.isEmpty else { return false }
        if scheme == "https" { return true }
        return localHosts.contains(host)
    }

    // MARK: dotted versions

    /// `1`, `1.2` or `1.2.3`: digits only, at most three parts.
    static func isDotted(_ s: String) -> Bool {
        let parts = s.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...3).contains(parts.count) else { return false }
        return parts.allSatisfy { !$0.isEmpty && $0.utf8.count <= 9 && $0.utf8.allSatisfy { $0 >= 48 && $0 <= 57 } }
    }

    /// Numeric per part, missing parts are 0. A part that isn't a number counts as 0.
    static func compareDotted(_ a: String, _ b: String) -> ComparisonResult {
        func parts(_ s: String) -> [Int] {
            s.split(separator: ".").map { p in Int(p.prefix { $0.isNumber }) ?? 0 }
        }
        let x = parts(a), y = parts(b)
        for i in 0..<max(x.count, y.count) {
            let l = i < x.count ? x[i] : 0, r = i < y.count ? y[i] : 0
            if l != r { return l < r ? .orderedAscending : .orderedDescending }
        }
        return .orderedSame
    }

    // MARK: parse

    public static func parse(_ data: Data, allowLocal: Bool = false) throws -> PackList {
        guard data.count <= maxBytes else { throw Refused(problems: ["the list is bigger than \(maxBytes) bytes"]) }
        guard let obj = try? JSONSerialization.jsonObject(with: data), let top = obj as? [String: Any] else {
            throw Refused(problems: ["the list is not a JSON object"])
        }
        guard top["format"] as? String == format else { throw Refused(problems: ["the list's format is not \(format)"]) }
        guard let packs = top["packs"] as? [Any] else { throw Refused(problems: ["the list has no packs array"]) }
        guard packs.count <= maxEntries else { throw Refused(problems: ["the list has more than \(maxEntries) packs"]) }

        var problems: [String] = []
        var entries: [Entry] = []
        var seen = Set<String>()
        for (i, raw) in packs.enumerated() {
            var bad: [String] = []
            guard let d = raw as? [String: Any] else { problems.append("pack \(i + 1): not an object"); continue }
            func fail(_ s: String) { bad.append("pack \(i + 1): \(s)") }

            let id = d["id"] as? String
            if let id, ReelPack.isSlug(id) {
                if !seen.insert(id).inserted { fail("the id \(id) is listed twice") }
            } else { fail("id must be a lower-case slug") }

            let version = integer(d["version"])
            if version == nil || version! < 1 { fail("version must be a whole number, 1 or more") }

            let title = d["title"] as? String
            if title == nil || !plainLine(title!, max: 200) || title!.isEmpty { fail("title must be 1 to 200 characters on one line") }

            let size = integer(d["size"])
            if size == nil || !(1...ReelPack.Limits.standard.maxPackBytes).contains(size!) {
                fail("size must be a whole number of bytes, 1 to \(ReelPack.Limits.standard.maxPackBytes)")
            }

            let sha = d["sha256"] as? String
            if sha == nil || sha!.utf8.count != 64 || !sha!.utf8.allSatisfy({ ($0 >= 48 && $0 <= 57) || ($0 >= 97 && $0 <= 102) }) {
                fail("sha256 must be 64 lower-case hex characters")
            }

            var url: URL?
            if let s = d["url"] as? String, s.utf8.count <= 2_000, let u = URL(string: s), isAllowed(u, allowLocal: allowLocal) { url = u }
            else { fail(allowLocal ? "url must be https (or a local address)" : "url must be https") }

            var needs: String?
            if let v = d["needs"] {
                if let s = v as? String, isDotted(s) { needs = s } else { fail("needs must be a version such as 1.2") }
            }

            var credit: String?
            if let v = d["credit"] {
                if let s = v as? String, s.count <= 1_000 { credit = s } else { fail("credit must be text of 1000 characters or fewer") }
            }

            var note: String?
            if let v = d["note"] {
                if let s = v as? String, plainLine(s, max: 200) { note = s } else { fail("note must be 200 characters or fewer on one line") }
            }

            var lengths: [LengthTime] = []
            if let v = d["lengths"] {
                if let arr = v as? [Any] {
                    var last = -1
                    for item in arr {
                        guard let l = item as? [String: Any], let name = l["length"] as? String,
                              let at = ReelPack.lengthNames.firstIndex(of: name), at > last,
                              let secs = (l["seconds"] as? NSNumber), !isBool(secs),
                              secs.doubleValue.isFinite, secs.doubleValue > 0 else {
                            fail("lengths must be unique, in order (\(ReelPack.lengthNames.joined(separator: ", "))), with seconds above 0")
                            lengths = []
                            break
                        }
                        last = at
                        lengths.append(LengthTime(length: name, seconds: secs.doubleValue))
                    }
                } else { fail("lengths must be a list") }
            }

            if bad.isEmpty, let id, let version, let title, let size, let sha, let url {
                entries.append(Entry(id: id, version: version, title: title, size: size, sha256: sha, url: url,
                                     needs: needs, credit: credit, lengths: lengths, note: note))
            } else { problems.append(contentsOf: bad) }
            if problems.count > 20 { break }
        }
        if !problems.isEmpty { throw Refused(problems: Array(problems.prefix(20))) }
        return PackList(entries: entries)
    }

    static func isBool(_ n: NSNumber) -> Bool { CFGetTypeID(n) == CFBooleanGetTypeID() }

    /// A whole number (not a float, not a bool), or nil.
    static func integer(_ v: Any?) -> Int? {
        guard let n = v as? NSNumber, !isBool(n) else { return nil }
        switch String(cString: n.objCType) {
        case "c", "s", "i", "l", "q", "C", "S", "I", "L": return n.intValue
        case "Q": return n.uint64Value <= UInt64(Int.max) ? Int(n.uint64Value) : nil
        default: return nil
        }
    }

    /// At most `max` characters, no line breaks or other control characters.
    static func plainLine(_ s: String, max: Int) -> Bool {
        s.count <= max && !s.unicodeScalars.contains {
            $0.properties.generalCategory == .control || $0.value == 0x2028 || $0.value == 0x2029
        }
    }
}

/// What the list can offer for one entry, given what is installed or bundled.
public enum PackOffer: Equatable {
    case download
    case update(from: Int)
    case installed(version: Int, bundled: Bool)
    case needsNewer(String)

    public static func of(_ e: PackList.Entry, have: [PackStore.Entry], appVersion: String) -> PackOffer {
        let tooNew: String? = {
            if let n = e.needs, PackList.compareDotted(n, appVersion) == .orderedDescending { return n }
            return nil
        }()
        if let h = have.first(where: { $0.id == e.id }) {
            if h.version >= e.version { return .installed(version: h.version, bundled: h.readInPlace) }
            if let tooNew { return .needsNewer(tooNew) }
            return .update(from: h.version)
        }
        if let tooNew { return .needsNewer(tooNew) }
        return .download
    }
}
