import Foundation

// Help ▸ Credits (the app's page), built here so it can be tested: one entry for each bundled reel and pack, read from
// its own files, each with its credit and, when the reel has one, its `rights` notice (FORMAT-2 §6, D-0058). Nothing
// is typed in here, so a new reel credits itself.

public enum ReelCredits {
    public struct Entry: Equatable {
        public var title: String, credit: String, film: String, notice: String?
        public init(title: String, credit: String, film: String = "", notice: String? = nil) {
            self.title = title; self.credit = credit; self.film = film; self.notice = notice
        }
    }

    /// A reel's `rights` notice as written (trimmed, at most HouseReel.maxNoticeChars), or nil.
    public static func notice(top: [String: Any]) -> String? {
        guard let n = ((top["rights"] as? [String: Any])?["notice"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !n.isEmpty else { return nil }
        return String(n.prefix(HouseReel.maxNoticeChars))
    }

    /// The first `rights` notice among a pack's lengths' reels, in the pack's order, or nil.
    public static func notice(pack: URL) -> String? {
        guard let data = try? Data(contentsOf: pack.appendingPathComponent("pack.json")),
              let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let lengths = top["lengths"] as? [[String: Any]] else { return nil }
        for l in lengths {
            guard let rel = l["reel"] as? String, !rel.hasPrefix("/"), !rel.split(separator: "/").contains("..") else { continue }
            let url = pack.appendingPathComponent(rel)
            if let d = try? Data(contentsOf: url), d.count <= HouseReel.maxBytes,
               let t = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any], let n = notice(top: t) { return n }
        }
        return nil
    }

    /// The pack's own entry (its pack.json title and credit, and its reels' notice), or nil.
    public static func entry(pack: URL) -> Entry? {
        guard let data = try? Data(contentsOf: pack.appendingPathComponent("pack.json")),
              let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let title = top["title"] as? String, let credit = top["credit"] as? String else { return nil }
        return Entry(title: title, credit: credit, notice: notice(pack: pack))
    }

    /// Adds a pack's entry to the list once: an entry with the same title and credit already there (a house
    /// production of the same story) takes the pack's notice if it has none, so the notice is never dropped.
    public static func add(_ e: Entry, to entries: inout [Entry]) {
        if let i = entries.firstIndex(where: { $0.title == e.title && $0.credit == e.credit }) {
            if entries[i].notice == nil { entries[i].notice = e.notice }
        } else {
            entries.append(e)
        }
    }

    /// The page's HTML: each entry's title, its credit (the film's name in italics), and its notice after it.
    public static func html(_ entries: [Entry]) -> String {
        var body = "<h1>Credits</h1>\n<p>Each reel credits the work it is based on.</p>\n"
        for e in entries {
            var credit = escape(e.credit)
            if !e.film.isEmpty { credit = credit.replacingOccurrences(of: escape(e.film), with: "<em>\(escape(e.film))</em>") }
            body += "<h2>\(escape(e.title))</h2>\n<p>\(credit.isEmpty ? "No credit given." : credit)</p>\n"
            if let n = e.notice { body += "<p class=\"notice\">\(escape(n))</p>\n" }
        }
        if entries.isEmpty { body += "<p>No reels are bundled with this copy.</p>\n" }
        // the lettering in reels (D-0049): its licence file is bundled beside the font
        body += "<h2>Lettering</h2>\n<p>Balloons, cards and captions use Courier Prime, by The Courier Prime Project Authors, under the SIL Open Font License 1.1.</p>\n"
        return "<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><style>"
            + "body{font:15px/1.5 -apple-system,system-ui,sans-serif;margin:0;padding:28px 36px;background:Canvas;color:CanvasText}"
            + "h1{font-size:26px;margin:0 0 12px}h2{font-size:18px;margin-top:24px}"
            + "p.notice{border-left:3px solid #c8402f;padding-left:10px}</style></head><body>\n"
            + body + "</body></html>"
    }

    static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
    }
}
