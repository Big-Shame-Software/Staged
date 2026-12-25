import Foundation

// The reading speed (RT1, D-0074): how long the words stay, without touching the reel. While words are on screen (a
// title card, a balloon or a caption) the scene's clock runs at 1/k of the player's; outside them it runs at the
// player's. Slower gives the words k = 1.25 of their time, Faster 0.75; Standard is k = 1, the reel as written, and is
// never warped at all. Action under words stretches with them; action with no words on screen keeps its own timing.
// Only the player uses it: StageRender, the parity check, the web export and the reel maker play at Standard.

/// The player's reading speed.
public enum ReadingSpeed: String, CaseIterable, Sendable {
    case slower, standard, faster

    /// What the words' time is multiplied by.
    public var factor: Double {
        switch self {
        case .slower: return 1.25
        case .standard: return 1
        case .faster: return 0.75
        }
    }

    public var title: String {
        switch self {
        case .slower: return "Slower"
        case .standard: return "Standard"
        case .faster: return "Faster"
        }
    }
}

/// When words are on screen in one scene, and the warp of its clock. Times are on the scene's clock (0 at the scene's
/// start, its title card included). The spans are the union of every card, balloon and caption: where they overlap,
/// the clock is warped once over the union, not once per item. A later step-through mode can hold the player at a
/// span's end; nothing here assumes the factor is the same for every span.
public struct WordClock: Equatable, Sendable {
    /// Sorted, disjoint and not touching, each with a positive length, inside 0...length.
    public let spans: [ClosedRange<Double>]
    /// The scene's length on its own clock.
    public let length: Double
    /// Step-through reading (SP1, D-0075): each word item on its own, before any merging, from its start to its hold
    /// (its last drawn moment, `end − holdLead`, since an item draws while start ≤ t < end), sorted by start. Nothing in
    /// the warp reads these.
    public let items: [ClosedRange<Double>]
    /// Where the step-through mode holds, on the scene's clock: one per item's hold, sorted, with holds within
    /// `holdMerge` of each other kept once (the earliest, where every one of those items is still drawn).
    public let holds: [Double]

    /// An item's hold falls this long before its end, on its last drawn moment.
    public static let holdLead = 0.001
    /// Holds this close together are one hold.
    public static let holdMerge = 0.05

    /// Spans from any number of (start, end) pairs: clamped to the scene, empty ones dropped, overlapping or touching
    /// ones merged. `items` are the word items for the holds, one by one (nil: the same pairs as the spans).
    public init(length: Double, spans raw: [(Double, Double)], items rawItems: [(Double, Double)]? = nil) {
        let L = length.isFinite ? max(0, length) : 0
        self.length = L
        func clamp(_ pairs: [(Double, Double)]) -> [(Double, Double)] {
            pairs.compactMap { (a, b) -> (Double, Double)? in
                guard a.isFinite, b.isFinite else { return nil }
                let lo = min(max(0, a), L), hi = min(max(0, b), L)
                return hi > lo ? (lo, hi) : nil
            }.sorted { $0.0 < $1.0 }
        }
        let each = clamp(rawItems ?? raw).map { lo, hi in lo...max(lo, hi - WordClock.holdLead) }
        items = each
        var hs: [Double] = []
        for h in each.map(\.upperBound).sorted() where hs.last.map({ h - $0 > WordClock.holdMerge }) ?? true { hs.append(h) }
        holds = hs
        var out: [ClosedRange<Double>] = []
        let clamped = clamp(raw)
        for (lo, hi) in clamped {
            if let last = out.last, lo <= last.upperBound {
                out[out.count - 1] = last.lowerBound...max(last.upperBound, hi)
            } else {
                out.append(lo...hi)
            }
        }
        spans = out
    }

    /// Seconds of the scene with words on screen.
    public var wordSeconds: Double { spans.reduce(0) { $0 + $1.upperBound - $1.lowerBound } }

    /// Seconds of words on screen before scene time t.
    public func wordSeconds(before t: Double) -> Double {
        spans.reduce(0) { $0 + max(0, min(t, $1.upperBound) - $1.lowerBound) }
    }

    /// The player's time for scene time t, at factor k (beyond the scene's length the clock runs at 1). At k = 1, t.
    public func shown(_ t: Double, factor k: Double) -> Double {
        guard k != 1, k > 0, k.isFinite else { return t }
        return t + (k - 1) * wordSeconds(before: t)
    }

    /// The scene time for the player's time s, at factor k: the inverse of `shown`. At k = 1, s.
    public func sceneTime(_ s: Double, factor k: Double) -> Double {
        guard k != 1, k > 0, k.isFinite else { return s }
        var scene = 0.0, shownAt = 0.0
        for span in spans {
            let gap = span.lowerBound - scene
            if s <= shownAt + gap { return scene + (s - shownAt) }
            shownAt += gap; scene = span.lowerBound
            let w = span.upperBound - span.lowerBound
            if s <= shownAt + k * w { return scene + (s - shownAt) / k }
            shownAt += k * w; scene = span.upperBound
        }
        return scene + (s - shownAt)
    }

    /// The scene's length on the player's clock, at factor k.
    public func shownLength(factor k: Double) -> Double { shown(length, factor: k) }
}

extension HouseReel {
    /// Scene i's words on its own clock: the lead (the opening and the title card, which are all words), and every
    /// balloon and caption after it.
    public func wordClock(scene i: Int) -> WordClock {
        guard plans.indices.contains(i) else { return WordClock(length: 0, spans: []) }
        let p = plans[i], lead = p.lead
        var raw: [(Double, Double)] = lead > 0 ? [(0, lead)] : []
        let said = p.balloons.map { ($0.t0 + lead, $0.t1 + lead) } + p.captions.map { ($0.t0 + lead, $0.t1 + lead) }
        raw += said
        // the holds (SP1): the opening and the title card are an item each, then every balloon and caption
        let opening = p.opening?.seconds ?? 0
        let cards: [(Double, Double)] = [(0, opening), (opening, lead)]
        return WordClock(length: duration(scene: i), spans: raw, items: cards + said)
    }
}
