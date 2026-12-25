import AVFoundation
import CoreGraphics
import CoreMedia
import CoreVideo
import Foundation

// Export Video (VX1a, D-0077): one length of a house reel as an .mp4 for YouTube or any player. H.264 High at 30 fps,
// 1920×1080 or 1280×720, silent (no audio track; the soundscape is VX1b's). The frame fits the video's height with plain
// black bars at the sides; nothing is cropped or stretched. The words are drawn into the picture, as the player draws
// them, at Standard reading speed (D-0074): the reel as written.
//
// The writer (from VX1's trial): the video input pulls frames on its own queue (`requestMediaDataWhenReady`), never a
// loop polling it, and a watchdog fails the run when nothing has been taken for 60 s. Frames are drawn a batch at a time
// (4 per worker) into a pixel-buffer pool, so only a batch is ever held (swift-mac-memory-this-mac). The file is written
// in a temporary folder on the same disk and moved into place when finished; Cancel, a failure or the watchdog removes it.
//
// Drawing: several workers draw the frames of a batch at once from one HouseReel, which the player doesn't use.
// staging/1 reels are refused, so they are never drawn in parallel.

public enum VideoExport {
    /// The two sizes (owner, VX1): 1080p is the default.
    public enum Size: Int, CaseIterable, Sendable {
        case hd1080 = 1080, hd720 = 720
        public var width: Int { self == .hd1080 ? 1920 : 1280 }
        public var height: Int { rawValue }
        /// H.264's average bit rate: 8 Mb/s at 1080p, 5 Mb/s at 720p.
        public var bitRate: Int { self == .hd1080 ? 8_000_000 : 5_000_000 }
        public var label: String { "\(rawValue)p (\(width) × \(height))" }
    }

    public struct Options {
        public var size: Size = .hd1080
        /// Frames a second. 30 for every export; tests may use fewer.
        public var fps = 30
        /// Threads drawing frames at once (3: VX1's trial, then a clean Thread Sanitizer run).
        public var workers = 3
        /// Seconds with no frame taken before the run fails.
        public var watchdogSeconds: Double = 60
        /// Where the video starts on the reel, in seconds, and how long it is (nil: to the end). For tests and clips.
        public var from: Double = 0
        public var limit: Double? = nil
        /// Keep a 64-bit hash of every frame's picture, before encoding (the 1-worker against 3-worker test).
        public var hashes = false
        public init() {}
    }

    public struct Stats {
        public var width = 0, height = 0, fps = 0, frames = 0
        /// The video's length in seconds (frames / fps).
        public var seconds = 0.0
        public var bytes = 0
        /// Each frame's picture hash, when `Options.hashes` is set.
        public var hashes: [UInt64] = []
    }

    /// The word for what a refused reel can't do (the same licence rule as the web page, HT1).
    public static let refusalWhat = "be exported as a video"
    public static let olderReel = "This older kind of reel can't be saved as a video yet."

    /// Why a reel can't be exported as a video at all, known without drawing it (an older staging/1 reel). Nil when it
    /// can be tried; the licence check comes when it is exported.
    public static func notExportable(_ url: URL) -> String? {
        ReelExport.notExportable(url) == nil ? nil : olderReel
    }

    /// The length a pack's video starts on: the one being watched, else the trailer, else the first.
    public static func defaultLength(_ names: [String], watching: String?) -> String? {
        if let w = watching, names.contains(w) { return w }
        return names.contains("trailer") ? "trailer" : names.first
    }

    /// The source for a pack folder (one of its lengths: `length`, or the default) or a house reel file. Throws
    /// ReelExport.Refused for an older reel, a pack that can't be read or has no such length, or a licence.
    public static func source(_ url: URL, length: String? = nil) throws -> ReelExport.Source {
        if ReelExport.isPack(url) {
            guard let info = ReelPack.readInfo(url) else { throw ReelExport.Refused(message: "This pack can't be read, so it can't be exported.") }
            if let r = ReelExport.licenceRefusal(info.licence.map { [$0] } ?? [], what: refusalWhat) { throw r }
            let pick = length ?? defaultLength(info.lengths.map(\.length), watching: nil)
            return try ReelExport.source(url, length: pick)
        }
        if let why = notExportable(url) { throw ReelExport.Refused(message: why) }
        if let r = ReelExport.licenceRefusal(try ReelExport.enclosingLicences(url), what: refusalWhat) { throw r }
        return try ReelExport.source(url, length: length)
    }

    /// The picture's size in the video: the frame fitted to the height at its own shape, as `HouseReel.image` rounds it,
    /// so the frame is drawn pixel for pixel; a frame wider than the video fits the width instead. Never more than the
    /// video, never stretched.
    public static func fit(frame: CGSize, width W: Int, height H: Int) -> (width: Int, height: Int) {
        guard frame.width > 0, frame.height > 0, W > 0, H > 0 else { return (W, H) }
        let a = frame.width / frame.height
        // image(width:) makes the picture `width` wide and (width / a).rounded() high
        func high(_ w: Int) -> Int { Int((CGFloat(w) / a).rounded()) }
        if a >= CGFloat(W) / CGFloat(H) { return (W, min(H, high(W))) }
        var w = Int((CGFloat(H) * a).rounded())
        while w > 1 && high(w) > H { w -= 1 }
        return (min(W, w), min(H, high(w)))
    }

    /// The frames a length of `seconds` takes at `fps`: every frame that starts inside it.
    public static func frameCount(seconds: Double, fps: Int) -> Int {
        guard seconds > 0, fps > 0 else { return 0 }
        return max(1, Int((seconds * Double(fps) - 1e-6).rounded(.up)))
    }

    /// Writes the source's one length to `url` as an .mp4, refusing first if a drawing it uses carries a licence.
    /// `progress` gets the fraction done (0 to 1) on the calling thread; `cancelled` is polled and stops the export with
    /// CancellationError. A cancelled or failed export leaves no file.
    public static func write(_ source: ReelExport.Source, to url: URL, options: Options = Options(),
                             progress: ((Double) -> Void)? = nil, cancelled: (() -> Bool)? = nil) throws -> Stats {
        guard source.lengths.count == 1, let length = source.lengths.first else { throw StageError("a video holds one length") }
        let reel = try HouseReel(path: length.path)
        let licences = reel.licences + (try ReelExport.enclosingLicences(URL(fileURLWithPath: length.path)))
        if let r = ReelExport.licenceRefusal(licences, what: refusalWhat) { throw r }
        return try write(reel, to: url, options: options, sink: { try AssetSink(url: $0, size: options.size, fps: options.fps) },
                         progress: progress, cancelled: cancelled)
    }

    // MARK: the run

    /// The run itself, with the writer made by `sink` (a stand-in in the watchdog's test).
    static func write(_ reel: HouseReel, to url: URL, options o: Options, sink makeSink: (URL) throws -> VideoSink,
                      progress: ((Double) -> Void)?, cancelled: (() -> Bool)?) throws -> Stats {
        guard [Size.hd1080, .hd720].contains(o.size), (1...60).contains(o.fps) else { throw StageError("that video size can't be made") }
        let W = o.size.width, H = o.size.height, fps = o.fps
        let tl = StageTimeline(durations: (0..<reel.sceneCount).map { max(1, reel.duration(scene: $0)) })
        let from = min(max(0, o.from), tl.total)
        let seconds = min(tl.total - from, o.limit.map { max(0, $0) } ?? .infinity)
        let n = frameCount(seconds: seconds, fps: fps)
        guard n > 0 else { throw StageError("there is nothing to export") }
        if cancelled?() == true { throw CancellationError() }
        // each scene's picture size, once
        let fits = (0..<reel.sceneCount).map { i in fit(frame: reel.frameSize(scene: i) ?? CGSize(width: 16, height: 9), width: W, height: H) }

        // the file is written in a folder of its own on the same disk (AVAssetWriter keeps its own scratch file beside
        // it while it moves the index to the front), then moved into place; the folder goes in every case
        let work = (try? FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: url, create: true))
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("staged-video-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: work) }
        let temp = work.appendingPathComponent("video.part.mp4")

        let sink = try makeSink(temp)
        guard let pool = makePool(width: W, height: H) else { throw StageError("the video's frames couldn't be made") }
        let frameAt: (Int) -> (scene: Int, t: Double) = { k in
            let c = from + Double(k) / Double(fps)
            return (tl.index(at: c), tl.localTime(at: c))
        }
        let pump = Pump(sink: sink, frames: n, batch: max(4, 4 * max(1, o.workers)), workers: max(1, o.workers), pool: pool,
                        hashes: o.hashes) { k, pb in
            let at = frameAt(k)
            draw(reel, scene: at.scene, t: at.t, fit: fits[at.scene], into: pb, width: W, height: H)
        }
        let queue = DispatchQueue(label: "staged.video.frames")
        try sink.start(on: queue) { pump.more() }

        /// Stops the run: the pump stops, the writer is cancelled, and the queue is let finish what it is doing.
        func abort(_ e: Error) -> Error {
            pump.stop()
            sink.cancel()
            let drained = DispatchSemaphore(value: 0)
            queue.async { drained.signal() }
            _ = drained.wait(timeout: .now() + 10)
            return e
        }
        // the watchdog: the calling thread waits here, reporting progress and polling Cancel
        while pump.done.wait(timeout: .now() + 0.2) == .timedOut {
            progress?(Double(pump.appended) / Double(n))
            if cancelled?() == true { throw abort(CancellationError()) }
            if let f = sink.failure ?? pump.failure { throw abort(StageError("the video couldn't be written: \(f)")) }
            if pump.idleSeconds > o.watchdogSeconds {
                throw abort(StageError("the video writer stopped taking frames for \(Int(o.watchdogSeconds)) s (frame \(pump.appended) of \(n))"))
            }
        }
        if let f = pump.failure ?? sink.failure { throw abort(StageError("the video couldn't be written: \(f)")) }
        if cancelled?() == true { throw abort(CancellationError()) }
        // finishing: the encoder empties and the index moves to the front, which rewrites the file. Its own watchdog
        // waits while the scratch files still grow (a long reel on a slow disk takes a while); Cancel still works.
        let finished = DispatchSemaphore(value: 0)
        sink.finish(frames: n) { finished.signal() }
        var lastSize = -1, lastGrowth = Date()
        while finished.wait(timeout: .now() + 0.2) == .timedOut {
            if cancelled?() == true { throw CancellationError() }   // the writer finishes into a folder that is removed
            let size = folderBytes(work)
            if size != lastSize { lastSize = size; lastGrowth = Date() }
            if Date().timeIntervalSince(lastGrowth) > o.watchdogSeconds {
                throw StageError("the video writer didn't finish the file: nothing written for \(Int(o.watchdogSeconds)) s")
            }
        }
        if let f = sink.finishFailure { throw StageError("the video couldn't be finished: \(f)") }
        progress?(1)
        // an existing file is swapped for the new one in one step, so a failure keeps it
        if FileManager.default.fileExists(atPath: url.path) { _ = try FileManager.default.replaceItemAt(url, withItemAt: temp) }
        else { try FileManager.default.moveItem(at: temp, to: url) }
        var s = Stats()
        s.width = W; s.height = H; s.fps = fps; s.frames = n; s.seconds = Double(n) / Double(fps)
        s.bytes = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
        s.hashes = pump.frameHashes
        return s
    }

    /// Frame (scene i at t) into a pixel buffer: black, then the picture centred, pixel for pixel when it is the fitted
    /// size (always, for a house frame), else scaled down into the fitted box.
    static func draw(_ reel: HouseReel, scene i: Int, t: Double, fit: (width: Int, height: Int), into pb: CVPixelBuffer,
                     width W: Int, height H: Int) {
        CVPixelBufferLockBaseAddress(pb, [])
        defer { CVPixelBufferUnlockBaseAddress(pb, []) }
        autoreleasepool {
            guard let base = CVPixelBufferGetBaseAddress(pb),
                  let ctx = CGContext(data: base, width: W, height: H, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(pb),
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
            else { return }
            ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
            guard let img = reel.image(scene: i, t: t, width: CGFloat(fit.width)) else { return }
            var w = CGFloat(img.width), h = CGFloat(img.height)
            if img.width > fit.width || img.height > fit.height {
                let k = min(CGFloat(fit.width) / w, CGFloat(fit.height) / h)
                w = (w * k).rounded(.down); h = (h * k).rounded(.down)
                ctx.interpolationQuality = .high
            }
            ctx.draw(img, in: CGRect(x: ((CGFloat(W) - w) / 2).rounded(.down), y: ((CGFloat(H) - h) / 2).rounded(.down), width: w, height: h))
        }
    }

    /// The bytes of the files in a folder, for the finishing watchdog.
    static func folderBytes(_ dir: URL) -> Int {
        let items = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        return items.reduce(0) { $0 + ((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
    }

    static func makePool(width: Int, height: Int) -> CVPixelBufferPool? {
        let attrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any](),
        ]
        var pool: CVPixelBufferPool?
        CVPixelBufferPoolCreate(nil, nil, attrs as CFDictionary, &pool)
        return pool
    }

    /// A 64-bit hash of a picture's bytes, row by row, the row padding left out (VX1's trial).
    static func hash(_ pb: CVPixelBuffer) -> UInt64 {
        CVPixelBufferLockBaseAddress(pb, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pb) else { return 0 }
        let bpr = CVPixelBufferGetBytesPerRow(pb), w = CVPixelBufferGetWidth(pb), h = CVPixelBufferGetHeight(pb)
        var x: UInt64 = 0xcbf29ce484222325
        for y in 0..<h {
            let row = base.advanced(by: y * bpr).assumingMemoryBound(to: UInt64.self)
            for i in 0..<(w * 4 / 8) { x = (x ^ row[i]) &* 0x100000001b3; x ^= x >> 29 }
        }
        return x
    }
}

// MARK: - The writer and the pull

/// What the frames go into: one video input and its writer. `AssetSink` is AVAssetWriter; a test gives a stand-in.
protocol VideoSink: AnyObject {
    /// Starts writing; `more` is then called on `queue` whenever the input can take frames (its own pull queue).
    func start(on queue: DispatchQueue, more: @escaping @Sendable () -> Void) throws
    var isReadyForMoreMediaData: Bool { get }
    /// Appends frame `frame`; false when the writer refused it.
    func append(_ pb: CVPixelBuffer, frame: Int) -> Bool
    func markAsFinished()
    /// Why the writer failed, if it has.
    var failure: String? { get }
    /// Ends the session at `frames` and finishes the file; `done` is called when it has finished or failed.
    func finish(frames: Int, done: @escaping @Sendable () -> Void)
    /// After `done`: why the file wasn't finished, or nil when it was.
    var finishFailure: String? { get }
    func cancel()
}

final class AssetSink: VideoSink {
    let writer: AVAssetWriter
    let input: AVAssetWriterInput
    let adaptor: AVAssetWriterInputPixelBufferAdaptor
    let fps: Int

    init(url: URL, size: VideoExport.Size, fps: Int) throws {
        self.fps = fps
        do { writer = try AVAssetWriter(outputURL: url, fileType: .mp4) } catch { throw StageError("the video file can't be written there") }
        input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: size.width, AVVideoHeightKey: size.height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: size.bitRate,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                AVVideoMaxKeyFrameIntervalKey: fps,
                AVVideoAllowFrameReorderingKey: true,
            ] as [String: Any],
            AVVideoColorPropertiesKey: [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
            ],
        ])
        input.expectsMediaDataInRealTime = false
        adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: nil)
        guard writer.canAdd(input) else { throw StageError("the video writer won't take H.264") }
        writer.add(input)
        writer.shouldOptimizeForNetworkUse = true   // the index at the front of the file
        writer.directoryForTemporaryFiles = url.deletingLastPathComponent()   // its scratch file stays in the export's own folder
    }

    func start(on queue: DispatchQueue, more: @escaping @Sendable () -> Void) throws {
        guard writer.startWriting() else { throw StageError("the video couldn't be started: \(failure ?? "unknown")") }
        writer.startSession(atSourceTime: .zero)
        input.requestMediaDataWhenReady(on: queue, using: more)
    }

    var isReadyForMoreMediaData: Bool { input.isReadyForMoreMediaData }

    func append(_ pb: CVPixelBuffer, frame: Int) -> Bool {
        adaptor.append(pb, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: CMTimeScale(fps)))
    }

    func markAsFinished() { input.markAsFinished() }

    var failure: String? {
        guard writer.status == .failed else { return nil }
        return writer.error.map { ($0 as NSError).localizedDescription } ?? "the writer failed"
    }

    func finish(frames: Int, done: @escaping @Sendable () -> Void) {
        writer.endSession(atSourceTime: CMTime(value: CMTimeValue(frames), timescale: CMTimeScale(fps)))
        writer.finishWriting(completionHandler: done)
    }

    var finishFailure: String? { writer.status == .completed ? nil : (failure ?? "unknown") }

    func cancel() { if writer.status == .writing { writer.cancelWriting() } }
}

/// The video input's pull: called on the input's own queue whenever it can take frames, it hands over frames until
/// the input is full, drawing the next batch when the last one is used up. Its state is touched only on that queue;
/// what the waiting thread reads (progress, the last frame taken, a failure, the end) is behind a lock.
final class Pump: @unchecked Sendable {
    /// Weak: the writer holds its input, which holds this pull, so a strong link back would keep them all alive.
    weak var sink: VideoSink?
    let frames: Int, batch: Int, workers: Int, pool: CVPixelBufferPool, keepHashes: Bool
    let drawFrame: (Int, CVPixelBuffer) -> Void
    /// Left once, when the last frame is in or the pull fails.
    let done = DispatchSemaphore(value: 0)
    // on the queue only
    private var pending: [(Int, CVPixelBuffer)] = []
    private var next = 0
    private var over = false
    // behind the lock
    private let lock = NSLock()
    private var taken = 0, lastTaken = Date(), stopped = false, failed: String? = nil, hashes: [UInt64] = []

    init(sink: VideoSink, frames: Int, batch: Int, workers: Int, pool: CVPixelBufferPool, hashes: Bool,
         draw: @escaping (Int, CVPixelBuffer) -> Void) {
        self.sink = sink; self.frames = frames; self.batch = batch; self.workers = workers; self.pool = pool
        keepHashes = hashes; drawFrame = draw
        if hashes { self.hashes.reserveCapacity(frames) }
    }

    var appended: Int { lock.lock(); defer { lock.unlock() }; return taken }
    var idleSeconds: Double { lock.lock(); defer { lock.unlock() }; return Date().timeIntervalSince(lastTaken) }
    var failure: String? { lock.lock(); defer { lock.unlock() }; return failed }
    var frameHashes: [UInt64] { lock.lock(); defer { lock.unlock() }; return hashes }
    func stop() { lock.lock(); stopped = true; lock.unlock() }
    private var isStopped: Bool { lock.lock(); defer { lock.unlock() }; return stopped }

    private func end(_ failure: String?) {
        guard !over else { return }
        over = true
        pending = []
        if let f = failure { lock.lock(); failed = f; lock.unlock() } else { sink?.markAsFinished() }
        done.signal()
    }

    /// The input's pull (on its queue).
    func more() {
        while !over, let sink, sink.isReadyForMoreMediaData {
            if isStopped { over = true; pending = []; return }
            if pending.isEmpty {
                if next >= frames { end(nil); return }
                guard drawBatch() else { end("no frame buffer"); return }
                if isStopped { over = true; pending = []; return }   // stopped while the batch was drawn
            }
            let (f, pb) = pending.removeFirst()
            guard sink.append(pb, frame: f) else { end(sink.failure ?? "frame \(f) wasn't taken"); return }
            lock.lock(); taken = f + 1; lastTaken = Date(); lock.unlock()
        }
    }

    /// Draws the next batch into fresh buffers from the pool, the workers taking every `workers`-th frame.
    private func drawBatch() -> Bool {
        let n = min(batch, frames - next)
        var bufs: [CVPixelBuffer] = []
        bufs.reserveCapacity(n)
        for _ in 0..<n {
            var pb: CVPixelBuffer?
            guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pb) == kCVReturnSuccess, let b = pb else { return false }
            bufs.append(b)
        }
        let first = next, draw = drawFrame, w = min(workers, n)
        var batchHashes = [UInt64](repeating: 0, count: keepHashes ? n : 0)
        let hashing = keepHashes
        batchHashes.withUnsafeMutableBufferPointer { hp in
            let out = hp
            if w <= 1 {
                for j in 0..<n { draw(first + j, bufs[j]); if hashing { out[j] = VideoExport.hash(bufs[j]) } }
            } else {
                DispatchQueue.concurrentPerform(iterations: w) { k in
                    for j in stride(from: k, to: n, by: w) {
                        draw(first + j, bufs[j])
                        if hashing { out[j] = VideoExport.hash(bufs[j]) }
                    }
                }
            }
        }
        if hashing { lock.lock(); hashes += batchHashes; lock.unlock() }
        pending = (0..<n).map { (first + $0, bufs[$0]) }
        next += n
        return true
    }
}
