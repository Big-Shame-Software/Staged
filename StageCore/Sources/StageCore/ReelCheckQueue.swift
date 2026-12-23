import Foundation

// The reel maker's live check (RM1): the check `StageRender --check` makes, run on a reel's text after each edit,
// off the main thread. Only the newest request's result is delivered: a slow check of an older text never replaces
// a newer one. One check runs at a time; a request made while one runs waits, and any request it replaces is dropped
// unrun, so typing fast never piles up work.

public final class ReelCheckQueue: @unchecked Sendable {
    public struct Result {
        /// Which request this answers (1, 2, 3… in the order they were made).
        public let generation: Int
        public let problems: [String]
        public let fallbacks: [String]
        public let notes: [String]
        /// The reel as the check opened it (nil when it won't open), for drawing; used only on the delivery queue.
        public let reel: HouseReel?
    }

    private let lock = NSLock()
    private let work = DispatchQueue(label: "staged.reel-check", qos: .userInitiated)
    private let deliver: DispatchQueue
    private var latest = 0
    private var pending: (generation: Int, data: Data, reelDir: URL, done: (Result) -> Void)? = nil
    private var running = false
    /// The check itself; a test swaps in a slow one.
    let checker: (Data, URL) -> (check: StageReference.Check, reel: HouseReel?)

    public init(deliverOn queue: DispatchQueue = .main) {
        deliver = queue
        checker = { HouseReel.checked(data: $0, reelDir: $1) }
    }

    init(deliverOn queue: DispatchQueue, checker: @escaping (Data, URL) -> (check: StageReference.Check, reel: HouseReel?)) {
        deliver = queue
        self.checker = checker
    }

    /// The newest request made so far.
    public var generation: Int { lock.lock(); defer { lock.unlock() }; return latest }

    /// Asks for a check of this text. `done` gets the result on the delivery queue, only if no newer request has
    /// been made by then. Returns the request's generation.
    @discardableResult
    public func submit(_ data: Data, reelDir: URL, done: @escaping (Result) -> Void) -> Int {
        lock.lock()
        latest += 1
        let g = latest
        pending = (g, data, reelDir, done)
        let start = !running
        running = true
        lock.unlock()
        if start { work.async { self.drain() } }
        return g
    }

    private func drain() {
        while true {
            lock.lock()
            guard let job = pending else { running = false; lock.unlock(); return }
            pending = nil
            lock.unlock()
            let (c, reel) = autoreleasepool { checker(job.data, job.reelDir) }
            let r = Result(generation: job.generation, problems: c.problems, fallbacks: c.fallbacks, notes: c.notes, reel: reel)
            deliver.async {
                guard self.generation == r.generation else { return }
                job.done(r)
            }
        }
    }
}
