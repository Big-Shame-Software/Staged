import Foundation

/// The shots the viewer can pick. `middle` is the default for most scenes; `close` frames the scene tight; `wide` shows
/// the whole set.
public enum StageShot: String, CaseIterable {
    case wide, middle, close
}

/// The scene-time maths of a film: the scenes in order, each starting where the last one ends. Pure functions of the
/// durations, so the viewer's clock and the tests use the same numbers.
public struct StageTimeline {
    public let durations: [Double]
    public let starts: [Double]
    public let total: Double

    public init(durations: [Double]) {
        self.durations = durations
        var starts: [Double] = []
        var acc = 0.0
        for d in durations {
            starts.append(acc)
            acc += d
        }
        self.starts = starts
        self.total = acc
    }

    public var count: Int { durations.count }

    /// The scene playing at time t (clamped to the film): the last scene whose start is at or before t.
    public func index(at t: Double) -> Int {
        guard !starts.isEmpty else { return 0 }
        var i = 0
        for k in starts.indices where starts[k] <= t { i = k }
        return i
    }

    /// The time into the scene playing at t.
    public func localTime(at t: Double) -> Double {
        guard !starts.isEmpty else { return 0 }
        return max(0, t - starts[index(at: t)])
    }

    /// The time a scene starts, clamped to the film.
    public func start(of i: Int) -> Double {
        guard starts.indices.contains(i) else { return total }
        return starts[i]
    }

    /// The next scene's start after t, or the end of the film if t is in the last scene.
    public func nextBoundary(after t: Double) -> Double {
        for s in starts where s > t { return s }
        return total
    }

    /// The start of the scene that t is in, or the previous scene's start when t is exactly on a boundary.
    public func previousBoundary(before t: Double) -> Double {
        var prev = 0.0
        for s in starts where s < t { prev = s }
        return prev
    }

    /// Where the clock is after `dt` real seconds at a speed, clamped to the film.
    public func advance(from t: Double, by dt: Double, speed: Double) -> Double {
        min(total, max(0, t + dt * speed))
    }

    /// The reel clock (time since the reel started) at scene `i`, `local` seconds into it: the scene's start plus the
    /// local time. Phase 1 of the 1.0 features. Nothing draws from it yet; later phases read the sky and builds from it.
    public func reelClock(scene i: Int, local: Double) -> Double {
        start(of: i) + local
    }
}
