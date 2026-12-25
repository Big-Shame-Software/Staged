import CoreGraphics
import Foundation

// The reading test (RT1): real balloons and captions from the bundled packs, shown one at a time in house text, timed
// by the reader's own key press. The app shows it only in Debug builds. It measures how long a reader takes against
// `HouseText.readingSeconds`; the times stay in a file on the Mac. Nothing here changes how a reel plays.

public enum ReadingTest {
    /// One line of the test: a balloon (one piece of a spoken or thought text, as the player splits it) or a caption.
    public struct Line: Codable, Equatable {
        public var pack: String
        public var kind: String          // "balloon", "caption", "sound" (a caption shown as a sound) or "practice"
        public var text: String
        public var characters: Int       // the trimmed text, as readingSeconds counts it
        public var words: Int
        /// What the player gives it today: `HouseText.readingSeconds`.
        public var formulaSeconds: Double
    }

    /// One line as read: the seconds from the picture appearing to the key press.
    public struct Timed: Codable, Equatable {
        public var line: Line
        public var seconds: Double
        public init(line: Line, seconds: Double) { self.line = line; self.seconds = seconds }
    }

    /// The file the test writes (format `staged-reading-test/1`).
    public struct Result: Codable, Equatable {
        public var format = "staged-reading-test/1"
        /// UTC, ISO 8601.
        public var started: String
        public var finished: String
        public var seed: UInt64
        /// True when every test line was read (Escape stops early and keeps what was read).
        public var complete: Bool
        public var formula = "max(2, 1.5 + characters / 14)"
        public var lines: [Timed]
        public init(started: String, finished: String, seed: UInt64, complete: Bool, lines: [Timed]) {
            self.started = started; self.finished = finished; self.seed = seed; self.complete = complete; self.lines = lines
        }
    }

    /// Length bands, in characters, from a word or two to a full balloon (no bundled line is longer than 140). Each
    /// gives an equal share of the lines; the short bands are narrower, as most lines are short (the median is 42).
    public static let bands: [ClosedRange<Int>] = [1...15, 16...30, 31...45, 46...60, 61...80, 81...100, 101...120, 121...200]
    public static let practice = [
        "Good evening. Press space when you have read this.",
        "Read each line as you would while watching, then press space.",
    ]

    static func line(_ text: String, pack: String, kind: String) -> Line {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return Line(pack: pack, kind: kind, text: t, characters: t.count,
                    words: t.split(whereSeparator: { $0.isWhitespace }).count, formulaSeconds: HouseText.readingSeconds(t))
    }

    /// Every balloon piece and caption of a reel (staging/2), as the player shows them: spoken and thought text split
    /// into balloons of at most 140 characters, captions cut to 200.
    public static func candidates(reel url: URL, pack: String) -> [Line] {
        guard let data = try? Data(contentsOf: url),
              let top = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let scenes = top["scenes"] as? [[String: Any]] else { return [] }
        var out: [Line] = []
        for s in scenes {
            for a in s["actions"] as? [[String: Any]] ?? [] {
                guard let v = a["verb"] as? String, v == "say" || v == "think", let t = a["text"] as? String else { continue }
                for p in HouseText.split(t).prefix(HouseText.maxPieces) { out.append(line(p, pack: pack, kind: "balloon")) }
            }
            for c in s["captions"] as? [[String: Any]] ?? [] {
                guard let t = c["text"] as? String else { continue }
                out.append(line(String(t.prefix(HouseText.maxCaptionChars)), pack: pack, kind: c["sound"] as? Bool == true ? "sound" : "caption"))
            }
        }
        return out.filter { $0.characters > 0 && $0.text.contains(where: \.isLetter) }
    }

    /// `count` lines from the candidates, the same number from each length band (as near as the candidates allow),
    /// one caption first in each band that has one, then the packs in turn, with no text twice, in a random order. The same seed gives the same test.
    public static func pick(_ candidates: [Line], count: Int = 40, seed: UInt64) -> [Line] {
        var rng = SplitMix(seed)
        var seen = Set<String>()
        let unique = candidates.filter { seen.insert($0.text).inserted }
        let packs = Array(Set(unique.map(\.pack))).sorted()
        var pools = bands.map { b in unique.filter { b.contains($0.characters) } }
        for i in pools.indices { pools[i].shuffle(using: &rng) }
        var out: [Line] = []
        var b = 0, stalled = 0
        var turn = Array(repeating: 0, count: bands.count)
        var captioned = Array(repeating: false, count: bands.count)
        while out.count < count, stalled < bands.count {
            // the next pack in turn for this band that still has a line, else any
            var took = false
            // each band's first line is a caption, where the packs have one that long
            if !captioned[b], let j = pools[b].firstIndex(where: { $0.kind == "caption" || $0.kind == "sound" }) {
                out.append(pools[b].remove(at: j)); captioned[b] = true; stalled = 0; b = (b + 1) % bands.count; continue
            }
            captioned[b] = true
            for k in 0..<max(1, packs.count) {
                let want = packs.isEmpty ? nil : packs[(turn[b] + k) % packs.count]
                if let j = pools[b].firstIndex(where: { want == nil || $0.pack == want }) {
                    out.append(pools[b].remove(at: j)); turn[b] = (turn[b] + k + 1) % max(1, packs.count); took = true; break
                }
            }
            stalled = took ? 0 : stalled + 1
            b = (b + 1) % bands.count
        }
        out.shuffle(using: &rng)
        return out
    }

    /// The test's lines from the bundled packs' full reels.
    public static func lines(packs: [URL], count: Int = 40, seed: UInt64) -> [Line] {
        var all: [Line] = []
        for p in packs.sorted(by: { $0.path < $1.path }) {
            let name = p.deletingPathExtension().lastPathComponent
            all += candidates(reel: p.appendingPathComponent("reels/full.reel"), pack: name)
        }
        return pick(all, count: count, seed: seed)
    }

    /// The practice lines, timed but marked "practice" and left out of the comparison.
    public static var practiceLines: [Line] { practice.map { line($0, pack: "", kind: "practice") } }

    /// The picture for one line: a 16:9 house frame's paper with the line as the player draws it (a speech balloon
    /// over a speaker at the middle, or a caption at the top, a sound in brackets and italics), `width` pixels wide.
    public static func image(_ l: Line, width: CGFloat = 1280) -> CGImage? {
        let vb = CGRect(x: 0, y: 0, width: 960, height: 540)
        let W = max(16, width.rounded()), H = (W * 9 / 16).rounded()
        guard let ctx = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.setFillColor(HouseRGB(hex: "#f4efe1")!.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
        let lay = l.kind == "caption" || l.kind == "sound"
            ? HouseText.layout(view: vb, balloons: [], captions: [.init(text: l.text, sound: l.kind == "sound")])
            : HouseText.layout(view: vb, balloons: [.init(text: l.text, head: CGPoint(x: 480, y: 420))], captions: [])
        HouseText.withWorld(ctx, size: CGSize(width: W, height: H), viewBox: vb) { HouseText.drawText(lay, view: vb, in: ctx) }
        return ctx.makeImage()
    }

    /// Writes the result as `<folder>/reading-test-<UTC time>.json` (the folder is made if needed) and returns its URL.
    @discardableResult
    public static func write(_ r: Result, to folder: URL) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let stamp = r.started.replacingOccurrences(of: ":", with: "").replacingOccurrences(of: "-", with: "")
        let url = folder.appendingPathComponent("reading-test-\(stamp).json")
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try enc.encode(r).write(to: url, options: .atomic)
        return url
    }

    /// `<Application Support>/Staged/Reading Test`; nothing is created.
    public static var folder: URL? { PackStore.applicationSupportRoot()?.appendingPathComponent("Reading Test", isDirectory: true) }

    /// UTC, ISO 8601, to the second.
    public static func stamp(_ d: Date) -> String {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]; f.timeZone = TimeZone(identifier: "UTC")
        return f.string(from: d)
    }

    /// A small seeded generator, so a test can be given again exactly.
    struct SplitMix: RandomNumberGenerator {
        var state: UInt64
        init(_ seed: UInt64) { state = seed }
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }
}
