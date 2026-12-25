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
