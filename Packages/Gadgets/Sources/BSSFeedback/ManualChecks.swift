import Foundation

/// The checks a person has to run by hand, kept in the app's source folder as `docs/manual-checks.md`.
///
/// The file is plain Markdown so it reads fine in an editor and on GitHub:
///
///     ## 1. A group of checks
///
///     - [ ] **What to check** (added 2026-11-13)
///       - Do: …
///       - Look for: …
///
/// `##` lines start a group; `- [ ]` / `- [x]` lines are checks; indented lines under a check are its details.
/// Everything else is kept as it is. Ticking a check rewrites only its box.
public struct ManualChecks: Equatable, Sendable {
    public static let relativePath = "docs/manual-checks.md"

    public struct Check: Equatable, Sendable, Identifiable {
        /// The line number (0-based) of the `- [ ]` line. Stable until the file is edited elsewhere.
        public var id: Int { line }
        public let line: Int
        public let section: String
        public let title: String
        public let details: String
        public let done: Bool
        /// The line after the check's last line (its detail lines included, trailing blank lines not).
        public let end: Int
    }

    public let lines: [String]
    public let checks: [Check]

    public init(text: String) {
        let lines = text.components(separatedBy: "\n")
        var checks: [Check] = []
        var section = ""
        var i = 0
        while i < lines.count {
            let line = lines[i]
            if line.hasPrefix("## ") {
                section = String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                i += 1
                continue
            }
            if let (done, rest) = Self.box(line) {
                var details: [String] = []
                var j = i + 1
                while j < lines.count, Self.box(lines[j]) == nil, !lines[j].hasPrefix("#"),
                      lines[j].isEmpty || lines[j].first == " " || lines[j].first == "\t" {
                    details.append(lines[j])
                    j += 1
                }
                var end = j
                while end > i + 1, lines[end - 1].trimmingCharacters(in: .whitespaces).isEmpty { end -= 1 }
                checks.append(Check(line: i, section: section, title: Self.plain(rest),
                                    details: Self.dedent(details), done: done, end: end))
                i = j
                continue
            }
            i += 1
        }
        self.lines = lines
        self.checks = checks
    }

    public var text: String { lines.joined(separator: "\n") }

    /// A copy with the check on `line` ticked or unticked. Nil when that line is no longer a check.
    public func setting(line: Int, done: Bool) -> ManualChecks? {
        guard lines.indices.contains(line), Self.box(lines[line]) != nil,
              let open = lines[line].firstIndex(of: "[") else { return nil }
        var copy = lines
        var l = copy[line]
        let mark = l.index(after: open)
        l.replaceSubrange(mark...mark, with: done ? "x" : " ")
        copy[line] = l
        return ManualChecks(text: copy.joined(separator: "\n"))
    }

    /// A copy with a new open check added to the "New" group, which sits above any "Done" group.
    public func adding(title: String, details: String = "", today: Date = Date()) -> ManualChecks {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let stamp = Self.day.string(from: today)
        var entry = ["- [ ] **\(name)** (added \(stamp))"]
        for d in details.split(separator: "\n", omittingEmptySubsequences: true) {
            entry.append("  - \(d.trimmingCharacters(in: .whitespaces))")
        }
        var copy = lines
        while copy.last?.isEmpty == true { copy.removeLast() }
        if let header = Self.groupHeader(in: copy, named: "new") {
            // Insert after the last line that belongs to the New group.
            var end = header + 1
            while end < copy.count, !copy[end].hasPrefix("## ") { end += 1 }
            while end > header + 1, copy[end - 1].isEmpty { end -= 1 }
            copy.insert(contentsOf: entry, at: end)
        } else {
            let doneHeader = Self.groupHeader(in: copy, named: "done")
            let block = ["## New", ""] + entry + [""]
            if let d = doneHeader {
                copy.insert(contentsOf: block, at: d)
            } else {
                copy.append("")
                copy.append(contentsOf: block.dropLast())
            }
        }
        return ManualChecks(text: copy.joined(separator: "\n") + "\n")
    }

    /// A copy with every ticked check outside the Done group moved to the end of Done (created if missing).
    /// Each moved check's first line gets ` (done YYYY-MM-DD)`. Unticked checks and anything else stay put.
    public func movingTickedToDone(today: Date = Date()) -> ManualChecks {
        let ticked = checks.filter { $0.done && Self.normalize($0.section) != "done" }
        guard !ticked.isEmpty else { return self }
        let stamp = " (done \(Self.day.string(from: today)))"
        var moved: [String] = []
        for c in ticked {
            var block = Array(lines[c.line..<c.end])
            block[0] += stamp
            moved += block
        }
        var copy = lines
        // Remove from the bottom so earlier indices stay valid.
        for c in ticked.reversed() { copy.removeSubrange(c.line..<c.end) }
        if let header = Self.groupHeader(in: copy, named: "done") {
            var end = header + 1
            while end < copy.count, !copy[end].hasPrefix("## ") { end += 1 }
            while end > header + 1, copy[end - 1].isEmpty { end -= 1 }
            copy.insert(contentsOf: moved, at: end)
        } else {
            while copy.last?.isEmpty == true { copy.removeLast() }
            copy += ["", "## Done", ""] + moved
        }
        return ManualChecks(text: copy.joined(separator: "\n") + "\n")
    }

    /// Checks that are ticked but still outside the Done group.
    public var tickedOutsideDone: Int {
        checks.filter { $0.done && Self.normalize($0.section) != "done" }.count
    }

    public static func template(appName: String) -> String {
        """
        # Manual checks

        Checks for \(appName) that the automated tests can't cover. Run them by hand
        and tick each one when it passes (Help › Manual Checks… in a running build).

        ## New

        """
    }

    // MARK: - Parsing

    /// A group name for matching: lowercased, trimmed, and without a leading number such as `3. `.
    /// So "## 3. New" and "## new" both name the New group, but "## Renewals" does not.
    static func normalize(_ heading: String) -> String {
        var s = heading.trimmingCharacters(in: .whitespaces)
        if let r = s.range(of: #"^\d+[.)]?\s+"#, options: .regularExpression) { s.removeSubrange(r) }
        return s.lowercased().trimmingCharacters(in: .whitespaces)
    }

    /// The line index of the `## ` heading whose name is exactly `name` (after `normalize`).
    static func groupHeader(in lines: [String], named name: String) -> Int? {
        lines.firstIndex { $0.hasPrefix("## ") && normalize(String($0.dropFirst(3))) == name }
    }

    /// `(done, rest)` for a `- [ ] rest` / `- [x] rest` line at the left margin.
    static func box(_ line: String) -> (Bool, String)? {
        for (prefix, done) in [("- [ ] ", false), ("- [x] ", true), ("- [X] ", true), ("* [ ] ", false), ("* [x] ", true)]
        where line.hasPrefix(prefix) {
            return (done, String(line.dropFirst(prefix.count)))
        }
        return nil
    }

    /// The title without `**` and backticks.
    static func plain(_ s: String) -> String {
        s.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "`", with: "")
            .trimmingCharacters(in: .whitespaces)
    }

    static func dedent(_ lines: [String]) -> String {
        var out = lines
        while out.last?.trimmingCharacters(in: .whitespaces).isEmpty == true { out.removeLast() }
        let indent = out.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            .map { $0.prefix { $0 == " " || $0 == "\t" }.count }.min() ?? 0
        return out.map { String($0.dropFirst(min(indent, $0.count))) }.joined(separator: "\n")
    }

    private static let day: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
}

/// Reads and writes `docs/manual-checks.md` inside a source folder.
public enum ManualChecksFile {
    public static func url(in folder: URL) -> URL {
        folder.appending(path: ManualChecks.relativePath)
    }

    /// Nil when the file doesn't exist yet.
    public static func read(in folder: URL) throws -> ManualChecks? {
        let url = url(in: folder)
        guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else { return nil }
        return ManualChecks(text: try String(contentsOf: url, encoding: .utf8))
    }

    public static func write(_ checks: ManualChecks, in folder: URL) throws {
        let url = url(in: folder)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(checks.text.utf8).write(to: url, options: .atomic)
    }
}
