import Foundation

/// The player's clock (HT2): where the reel is at a date, at a speed, clamped to the reel. Asking it the time changes
/// nothing; the player stops it at the end with `stopAtEnd()`, at the moment `secondsToEnd(at:)` gave, whether or not
/// anything is drawing. (Before HT2 the clock stopped only when a drawn frame asked for a time past the end, so with
/// nothing drawing, the player said it was playing long after the reel was done.)
public struct PlayClock: Equatable {
    /// The reel's length in seconds.
    public var total: Double
    /// The reel time when the clock last started or stopped.
    public private(set) var base: Double = 0
    /// When the clock last started, or nil when stopped.
    public private(set) var startDate: Date? = nil
    public private(set) var speed: Double = 1

    public init(total: Double, at t: Double = 0, speed: Double = 1) {
        self.total = max(0, total)
        self.speed = speed
        base = min(max(0, t), self.total)
    }

    public var playing: Bool { startDate != nil }

    /// The reel time at a date: never past the end, never before the start.
    public func time(at date: Date) -> Double {
        guard let s = startDate else { return base }
        return min(total, max(0, base + date.timeIntervalSince(s) * speed))
    }

    /// Real seconds from `date` until the reel's end is reached, or nil when stopped.
    public func secondsToEnd(at date: Date) -> Double? {
        guard playing, speed > 0 else { return nil }
        return max(0, (total - time(at: date)) / speed)
    }

    /// Whether the clock is running and has reached the end.
    public func reachedEnd(at date: Date) -> Bool { playing && time(at: date) >= total }

    /// Starts the clock. At the end, the reel starts again from the beginning (the player's rule since 0.1.0).
    /// Returns true when it restarted from 0.
    @discardableResult
    public mutating func play(at date: Date) -> Bool {
        guard !playing else { return false }
        let restart = base >= total
        if restart { base = 0 }
        startDate = date
        return restart
    }

    /// Stops the clock where it is.
    public mutating func pause(at date: Date) {
        base = time(at: date)
        startDate = nil
    }

    /// Stops the clock at the end: the picture holds the last frame and the time reads the reel's length.
    public mutating func stopAtEnd() {
        base = total
        startDate = nil
    }

    /// Moves to a reel time, clamped; a running clock keeps running from there.
    public mutating func seek(to t: Double, at date: Date) {
        base = min(max(0, t), total)
        if playing { startDate = date }
    }

    /// Changes the speed from this moment on.
    public mutating func setSpeed(_ s: Double, at date: Date) {
        base = time(at: date)
        if playing { startDate = date }
        speed = s
    }
}

/// The stop at a reel's end (HT2): set from a running clock, it calls `onEnd` on its queue when the clock reaches the
/// end, with nothing asking the clock for the time. Setting it again, or from a stopped clock, cancels the last one.
public final class PlayEndTimer {
    private let queue: DispatchQueue
    private let onEnd: () -> Void
    private var work: DispatchWorkItem?

    public init(queue: DispatchQueue = .main, onEnd: @escaping () -> Void) {
        self.queue = queue
        self.onEnd = onEnd
    }

    /// Sets the stop for this clock; a stopped clock only cancels it.
    public func set(_ clock: PlayClock, now: Date = Date()) {
        cancel()
        guard let wait = clock.secondsToEnd(at: now) else { return }
        let w = DispatchWorkItem { [weak self] in self?.onEnd() }
        work = w
        // wall time, like the clock's own dates, so a Mac that slept through the end stops on waking
        queue.asyncAfter(wallDeadline: .now() + wait, execute: w)
    }

    public func cancel() {
        work?.cancel()
        work = nil
    }

    deinit { work?.cancel() }
}
