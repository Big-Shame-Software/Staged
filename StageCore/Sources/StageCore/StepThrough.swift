import Foundation

// Step-through reading (SP1, D-0075): a player mode in which the words wait for the viewer. When a card, balloon or
// caption has shown for its time, the player holds on its last drawn moment until the viewer presses Space; the action
// between words plays on its own clock. Built on `WordClock`: the holds are its items' ends, mapped through the
// reading speed's warp onto the player's timeline. Holds add no length and draw nothing: the player stops its clock
// there. Only the player uses it; StageRender, the parity check, the web export and the reel maker never hold.

/// The holds of an open reel on the player's timeline (reel time), at one reading speed.
public struct StepHolds: Equatable, Sendable {
    /// Reel times to hold at, sorted.
    public let times: [Double]
    /// Each word item on the reel's clock, from its start to its hold, sorted by start.
    public let items: [ClosedRange<Double>]

    public init(times: [Double], items: [ClosedRange<Double>]) {
        self.times = times.sorted()
        self.items = items.sorted { $0.lowerBound < $1.lowerBound }
    }

    public static let none = StepHolds(times: [], items: [])

    /// How close a time must be to a hold to count as on it.
    public static let tolerance = 1e-6

    /// The first hold strictly after reel time t, or nil: a player resuming from a hold doesn't hold there again.
    public func next(after t: Double) -> Double? {
        var lo = 0, hi = times.count
        while lo < hi { let mid = (lo + hi) / 2; if times[mid] <= t + StepHolds.tolerance { lo = mid + 1 } else { hi = mid } }
        return lo < times.count ? times[lo] : nil
    }

    /// Whether reel time t is a hold.
    public func isHold(_ t: Double) -> Bool { times.contains { abs($0 - t) <= StepHolds.tolerance } }

    /// Whether words are up at reel time t and still within their time: some item has started and not reached its hold.
    public func wordsUp(at t: Double) -> Bool {
        items.contains { $0.lowerBound <= t && t < $0.upperBound - StepHolds.tolerance }
    }

    /// What Space (or a click on the picture) does with the mode on.
    public enum Press: Equatable {
        /// At a hold: play on from it.
        case moveOn
        /// Words still within their time: go to that line's hold and play on from it (read faster).
        case jump(to: Double)
        /// No words up: play or pause, as Space does with the mode off.
        case playPause
    }

    /// The press at reel time t: `held` is whether the player is waiting at a hold, `playing` whether its clock runs.
    /// A paused player (not at a hold) plays, as with the mode off.
    public func press(at t: Double, held: Bool, playing: Bool) -> Press {
        if held { return .moveOn }
        if playing, wordsUp(at: t), let h = next(after: t) { return .jump(to: h) }
        return .playPause
    }
}

// MARK: the reading bar (ST1, D-0095)

extension StepHolds {
    /// How many words the reel stops at: the reading bar's "of N".
    public var count: Int { times.count }

    /// How far ends of items may sit after their hold and still be its words: holds within 0.05 s are one (D-0075).
    static let mergedEnds = 0.05

    /// The words the reading bar counts at reel time t, from 0: the words held at t, or else the next words to come.
    /// After the last hold, the last words. Nil for a reel with no words.
    public func position(at t: Double) -> Int? {
        guard !times.isEmpty else { return nil }
        return min(holdsBefore(t), times.count - 1)
    }

    /// How many holds come strictly before reel time t (a hold at t itself isn't counted).
    func holdsBefore(_ t: Double) -> Int {
        var lo = 0, hi = times.count
        while lo < hi { let mid = (lo + hi) / 2; if times[mid] < t - StepHolds.tolerance { lo = mid + 1 } else { hi = mid } }
        return lo
    }

    /// ⇧Space, Last Words: the reel time to play from to see the previous words again, or nil when there's nothing to
    /// go back to. The previous words are the ones before those held at t (or, playing, before the next to come);
    /// after the last hold, the last words. Playing on from the time given, the player holds at their end again.
    /// It crosses into the previous scene like any other words. At the reel's first words it plays them again from
    /// their start, if they have started; before they start it gives nil. Never later than t.
    public func back(at t: Double) -> Double? {
        guard !times.isEmpty else { return nil }
        let before = holdsBefore(t)
        let j = max(0, before - 1)
        let s = start(ofWords: j)
        return s <= t + StepHolds.tolerance ? s : nil
    }

    /// Where the words held at `times[j]` start: the earliest start of the items that end there, never before the hold
    /// ahead of them (so playing from it, the next hold is `times[j]`). With no such item, the hold ahead of them.
    public func start(ofWords j: Int) -> Double {
        let h = times[j], floor = j > 0 ? times[j - 1] : 0
        let ending = items.filter { $0.upperBound >= h - StepHolds.tolerance && $0.upperBound <= h + StepHolds.mergedEnds + StepHolds.tolerance }
        let s = ending.map(\.lowerBound).min() ?? floor
        return min(max(s, floor), h)
    }
}

/// What the reading bar shows (ST1, D-0095): with step-through on, it takes the scrub bar's place under the picture,
/// with Last Words and Next Words either side of the count and a short hint. With the mode off there is no bar.
public struct ReadingBar: Equatable, Sendable {
    /// "Words 7 of 41", or "No words in this reel".
    public let count: String
    /// What Space does now, in a few words; empty while playing.
    public let hint: String
    /// Whether Last Words (⇧Space) has somewhere to go.
    public let canGoBack: Bool

    public init(count: String, hint: String, canGoBack: Bool) {
        self.count = count; self.hint = hint; self.canGoBack = canGoBack
    }

    /// The bar at reel time t, or nil with the mode off (the scrub bar shows instead). `held`: waiting at a hold;
    /// `playing`: the clock runs; `total`: the reel's length on the player's timeline.
    public static func state(stepThrough: Bool, holds: StepHolds, at t: Double, held: Bool, playing: Bool,
                             total: Double) -> ReadingBar? {
        guard stepThrough else { return nil }
        let back = holds.back(at: t) != nil
        guard let i = holds.position(at: t) else {
            return ReadingBar(count: "No words in this reel", hint: playing ? "" : "Space to play", canGoBack: false)
        }
        let count = "Words \(i + 1) of \(holds.count)"
        let hint: String
        if held { hint = i == holds.count - 1 ? "Space plays to the end" : "Space for the next" }
        else if playing { hint = "" }
        else if t >= total - StepHolds.tolerance { hint = "The end" }
        else { hint = "Space to play" }
        return ReadingBar(count: count, hint: hint, canGoBack: back)
    }
}

extension HouseReel {
    /// What is written on screen in scene i at scene time t (its clock, the lead included), for VoiceOver at a hold:
    /// the opening or the title card's lines, else each balloon and caption showing then. Empty with no words up.
    public func words(scene i: Int, at t: Double) -> [String] {
        guard plans.indices.contains(i) else { return [] }
        let p = plans[i]
        let opening = p.opening?.seconds ?? 0
        func card(_ c: HouseCard) -> String { ([c.title] + c.lines).filter { !$0.isEmpty }.joined(separator: ". ") }
        if let o = p.opening, t < opening { return [card(o)] }
        if let c = p.card, t < p.lead { return [card(c)] }
        let at = t - p.lead
        return p.balloons.filter { $0.t0 <= at && at < $0.t1 }.map(\.text)
            + p.captions.filter { $0.t0 <= at && at < $0.t1 }.map(\.text)
    }
}

extension StageRunner {
    /// The open reel's holds at a reading speed (SP1): each scene's `WordClock` holds and items, through the speed's
    /// warp, placed on `timeline(speed:)`. A hold at or past a scene's end on the timeline is left out. A reel with no
    /// words has none.
    public static func stepHolds(speed: ReadingSpeed) -> StepHolds {
        let tl = timeline(speed: speed)
        var times: [Double] = [], items: [ClosedRange<Double>] = []
        for i in 0..<tl.count {
            let c = wordClock(sceneIndex: i), start = tl.start(of: i), end = start + tl.durations[i]
            for h in c.holds {
                let r = start + c.shown(h, factor: speed.factor)
                if r < end { times.append(r) }
            }
            for it in c.items {
                let a = start + c.shown(it.lowerBound, factor: speed.factor)
                let b = start + c.shown(it.upperBound, factor: speed.factor)
                if a < end { items.append(a...min(b, end)) }
            }
        }
        return StepHolds(times: times, items: items)
    }

    /// The words on screen at a reel time at a reading speed (VoiceOver at a hold); empty for a reel with no words.
    public static func words(atReelTime t: Double, speed: ReadingSpeed) -> [String] {
        guard let h = houseReel else { return [] }
        let tl = timeline(speed: speed)
        guard tl.count > 0 else { return [] }
        let i = tl.index(at: t)
        return h.words(scene: i, at: sceneTime(sceneIndex: i, shown: tl.localTime(at: t), speed: speed))
    }
}
