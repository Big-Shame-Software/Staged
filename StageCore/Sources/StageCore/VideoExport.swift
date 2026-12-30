import AVFoundation
import CoreGraphics
import CoreMedia
import CoreVideo
import Foundation

// Export Video (VX1a, D-0077): one length of a house reel as an .mp4 for YouTube or any player. H.264 High at 30 fps,
// 1920×1080 or 1280×720. With sound (VX1b, D-0078, the default), an AAC-LC track at 48 kHz stereo, 160 kb/s, carries the
// soundscape made in code (Soundscape); without it there is no audio track at all, and the file is as VX1a wrote it.
// The frame fits the video's height with plain
// black bars at the sides; nothing is cropped or stretched. The words are drawn into the picture, as the player draws
// them, at Standard reading speed (D-0074): the reel as written.
//
// The writer (from VX1's trial): the video input pulls frames on its own queue (`requestMediaDataWhenReady`), never a
// loop polling it, and a watchdog fails the run when nothing has been taken for 60 s. The sound has its own input and
// its own pull queue (never one loop polling both: VX1's first writer deadlocked that way), made in order a tenth of a
// second at a time; the watchdog covers both inputs. Frames are drawn a batch at a time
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
        /// The soundscape (VX1b): on by default. Off writes no audio track, exactly as VX1a did.
        public var sound = true
        public init() {}
    }

    public struct Stats {
        public var width = 0, height = 0, fps = 0, frames = 0
        /// The video's length in seconds (frames / fps).
        public var seconds = 0.0
        public var bytes = 0
        /// Each frame's picture hash, when `Options.hashes` is set.
        public var hashes: [UInt64] = []
        /// The sound: whether there is any, its length in seconds, and each scene's levels as made.
        public var sound = false
        public var soundSeconds = 0.0
        public var soundReport: [Soundscape.SceneReport] = []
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
        return try write(reel, to: url, options: options,
                         sink: { try AssetSink(url: $0, size: options.size, fps: options.fps, sound: options.sound) },
                         progress: progress, cancelled: cancelled)
    }

    // MARK: the run

    /// What happens to an export's working folder: made (where), made after the item replacement folder couldn't be
    /// (`fallback`), and removed. For the Debug app's release check only (VT1b, D-0096): it logs each one, so check 10
    /// knows which folder to watch. Not part of StageCore's interface, and nothing is told unless the hook is set.
    @_spi(StagedDebug) public enum WorkFolderEvent: Sendable {
        case made(URL, fallback: Bool)
        case removed(URL)
    }
    /// Set once by the Debug app at launch; nil (nothing told) everywhere else.
    @_spi(StagedDebug) public static var workFolderEvents: (@Sendable (WorkFolderEvent) -> Void)? = nil

    /// Seconds, for the watchdogs: the wall clock. Only the watchdogs' tests pass another (VT1).
    typealias Clock = @Sendable () -> Double
    static let wallClock: Clock = { Date().timeIntervalSinceReferenceDate }

    /// The run itself, with the writer made by `sink` (a stand-in in the watchdog's test). `clock` is what the watchdogs
    /// measure idle time by; a test passes its own so a busy Mac can't make them fire early.
    static func write(_ reel: HouseReel, to url: URL, options o: Options, sink makeSink: (URL) throws -> VideoSink,
                      progress: ((Double) -> Void)?, cancelled: (() -> Bool)?, clock: @escaping Clock = wallClock) throws -> Stats {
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
        let replacement = try? FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: url, create: true)
        let work = replacement
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("staged-video-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
        let told = workFolderEvents
        told?(.made(work, fallback: replacement == nil))
        defer {
            try? FileManager.default.removeItem(at: work)
            if !FileManager.default.fileExists(atPath: work.path) { told?(.removed(work)) }   // told only once it is really gone
        }
        let temp = work.appendingPathComponent("video.part.mp4")

        let sink = try makeSink(temp)
        guard let pool = makePool(width: W, height: H) else { throw StageError("the video's frames couldn't be made") }
        // the sound: exactly as long as the video (its frames over the frame rate), from the same place on the reel
        let sound = o.sound ? Soundscape(reel: reel, from: from, seconds: Double(n) / Double(fps)) : nil
        if sound != nil && !sink.hasSound { throw StageError("the video writer can't take sound") }
        sound?.prepare()   // the first scene's sound levelled before either pull starts, so it isn't counted as a stall
        let frameAt: (Int) -> (scene: Int, t: Double) = { k in
            let c = from + Double(k) / Double(fps)
            return (tl.index(at: c), tl.localTime(at: c))
        }
        let pump = Pump(sink: sink, frames: n, batch: max(4, 4 * max(1, o.workers)), workers: max(1, o.workers), pool: pool,
                        hashes: o.hashes, clock: clock) { k, pb in
            let at = frameAt(k)
            draw(reel, scene: at.scene, t: at.t, fit: fits[at.scene], into: pb, width: W, height: H)
        }
        let queue = DispatchQueue(label: "staged.video.frames")
        let soundQueue = DispatchQueue(label: "staged.video.sound")
        let soundPump = sound.flatMap { s in SoundPump(sink: sink, sound: s, done: pump.done, clock: clock) }
        if sound != nil && soundPump == nil { throw StageError("the video's sound couldn't be made") }
        try sink.start(on: queue) { pump.more() }
        if let sp = soundPump { sink.startSound(on: soundQueue) { sp.more() } }

        /// Stops the run: the pumps stop, the writer is cancelled, and the queues are let finish what they are doing.
        func abort(_ e: Error) -> Error {
            pump.stop()
            soundPump?.stop()
            sink.cancel()
            let drained = DispatchSemaphore(value: 0)
            queue.async { drained.signal() }
            _ = drained.wait(timeout: .now() + 10)
            if soundPump != nil {
                let soundDrained = DispatchSemaphore(value: 0)
                soundQueue.async { soundDrained.signal() }
                _ = soundDrained.wait(timeout: .now() + 10)
            }
            return e
        }
        /// True when every input has had all it takes (or a pump has ended on a failure).
        func over() -> Bool { pump.ended && (soundPump?.ended ?? true) }
        // the watchdog: the calling thread waits here, reporting progress and polling Cancel. It fires when no input
        // still owed anything has taken any for the watchdog's time.
        while !over() {
            if pump.done.wait(timeout: .now() + 0.2) == .success { continue }
            let soundDone = soundPump.map { Double($0.appended) / Double(max(1, $0.total)) } ?? 1
            progress?(min(Double(pump.appended) / Double(n), soundDone))
            if cancelled?() == true { throw abort(CancellationError()) }
            if let f = sink.failure ?? pump.failure ?? soundPump?.failure { throw abort(StageError("the video couldn't be written: \(f)")) }
            var idle = pump.ended ? Double.infinity : pump.idleSeconds
            if let sp = soundPump, !sp.ended { idle = min(idle, sp.idleSeconds) }
            if idle > o.watchdogSeconds {
                let heard = soundPump.map { String(format: "; sound %.1f of %.1f s", Double($0.appended) / Soundscape.rate, Double($0.total) / Soundscape.rate) } ?? ""
                throw abort(StageError("the video writer stopped taking frames for \(Int(o.watchdogSeconds)) s (frame \(pump.appended) of \(n)\(heard))"))
            }
        }
        if let f = pump.failure ?? soundPump?.failure ?? sink.failure { throw abort(StageError("the video couldn't be written: \(f)")) }
        if cancelled?() == true { throw abort(CancellationError()) }
        // finishing: the encoder empties and the index moves to the front, which rewrites the file. Its own watchdog
        // waits while the scratch files still grow (a long reel on a slow disk takes a while); Cancel still works.
        let finished = DispatchSemaphore(value: 0)
        sink.finish(frames: n) { finished.signal() }
        var lastSize = -1, lastGrowth = clock()
        while finished.wait(timeout: .now() + 0.2) == .timedOut {
            if cancelled?() == true { throw CancellationError() }   // the writer finishes into a folder that is removed
            let size = folderBytes(work)
            if size != lastSize { lastSize = size; lastGrowth = clock() }
            if clock() - lastGrowth > o.watchdogSeconds {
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
        if let sp = soundPump {
            s.sound = true
            s.soundSeconds = Double(sp.appended) / Soundscape.rate
            s.soundReport = sp.report()
        }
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
    /// The sound's input (VX1b), when the writer has one: it pulls on its own queue, as the video's does.
    var hasSound: Bool { get }
    func startSound(on queue: DispatchQueue, more: @escaping @Sendable () -> Void)
    var isReadyForMoreSound: Bool { get }
    /// Appends a buffer of sound; false when the writer refused it.
    func appendSound(_ buffer: CMSampleBuffer) -> Bool
    func markSoundFinished()
}

extension VideoSink {
    var hasSound: Bool { false }
    func startSound(on queue: DispatchQueue, more: @escaping @Sendable () -> Void) {}
    var isReadyForMoreSound: Bool { false }
    func appendSound(_ buffer: CMSampleBuffer) -> Bool { false }
    func markSoundFinished() {}
}

final class AssetSink: VideoSink {
    let writer: AVAssetWriter
    let input: AVAssetWriterInput
    let adaptor: AVAssetWriterInputPixelBufferAdaptor
    let fps: Int
    /// The sound's input, when the export has sound: added after the video's, so a silent file is as VX1a wrote it.
    let soundInput: AVAssetWriterInput?

    init(url: URL, size: VideoExport.Size, fps: Int, sound: Bool = false) throws {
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
        if sound {
            // AAC-LC, 48 kHz stereo, 160 kb/s (VX1's plan)
            let a = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: Soundscape.rate, AVNumberOfChannelsKey: 2,
                AVEncoderBitRateKey: 160_000,
            ])
            a.expectsMediaDataInRealTime = false
            guard writer.canAdd(a) else { throw StageError("the video writer won't take AAC sound") }
            writer.add(a)
            soundInput = a
        } else {
            soundInput = nil
        }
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

    var hasSound: Bool { soundInput != nil }
    func startSound(on queue: DispatchQueue, more: @escaping @Sendable () -> Void) { soundInput?.requestMediaDataWhenReady(on: queue, using: more) }
    var isReadyForMoreSound: Bool { soundInput?.isReadyForMoreMediaData ?? false }
    func appendSound(_ buffer: CMSampleBuffer) -> Bool { soundInput?.append(buffer) ?? false }
    func markSoundFinished() { soundInput?.markAsFinished() }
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
    private var taken = 0, lastTaken: Double, stopped = false, failed: String? = nil, hashes: [UInt64] = [], isEnded = false
    let clock: VideoExport.Clock

    init(sink: VideoSink, frames: Int, batch: Int, workers: Int, pool: CVPixelBufferPool, hashes: Bool,
         clock: @escaping VideoExport.Clock = VideoExport.wallClock, draw: @escaping (Int, CVPixelBuffer) -> Void) {
        self.sink = sink; self.frames = frames; self.batch = batch; self.workers = workers; self.pool = pool
        keepHashes = hashes; drawFrame = draw; self.clock = clock; lastTaken = clock()
        if hashes { self.hashes.reserveCapacity(frames) }
    }

    var appended: Int { lock.lock(); defer { lock.unlock() }; return taken }
    var idleSeconds: Double { let now = clock(); lock.lock(); defer { lock.unlock() }; return now - lastTaken }
    var failure: String? { lock.lock(); defer { lock.unlock() }; return failed }
    var frameHashes: [UInt64] { lock.lock(); defer { lock.unlock() }; return hashes }
    /// True once the last frame is in, or the pull has failed.
    var ended: Bool { lock.lock(); defer { lock.unlock() }; return isEnded }
    func stop() { lock.lock(); stopped = true; lock.unlock() }
    private var isStopped: Bool { lock.lock(); defer { lock.unlock() }; return stopped }

    private func end(_ failure: String?) {
        guard !over else { return }
        over = true
        pending = []
        if failure == nil { sink?.markAsFinished() }
        lock.lock(); failed = failure; isEnded = true; lock.unlock()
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
            let now = clock()
            lock.lock(); taken = f + 1; lastTaken = now; lock.unlock()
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

/// The sound input's pull (VX1b): called on its own queue whenever the input can take sound, it makes the soundscape a
/// tenth of a second at a time, in order, and hands it over until the input is full. The soundscape is touched only on
/// that queue until the pull has ended; what the waiting thread reads is behind a lock.
final class SoundPump: @unchecked Sendable {
    weak var sink: VideoSink?
    let sound: Soundscape
    /// Samples a buffer: 4,800 (0.1 s).
    let chunk = 4800
    let format: CMAudioFormatDescription
    /// The video pump's: either pump leaves it when it ends, to wake the waiting thread.
    let done: DispatchSemaphore
    let total: Int
    // on the queue only
    private var over = false
    // behind the lock
    private let lock = NSLock()
    private var taken = 0, lastTaken: Double, stopped = false, failed: String? = nil, isEnded = false
    let clock: VideoExport.Clock

    init?(sink: VideoSink, sound: Soundscape, done: DispatchSemaphore, clock: @escaping VideoExport.Clock = VideoExport.wallClock) {
        self.sink = sink; self.sound = sound; self.done = done; total = sound.sampleCount
        self.clock = clock; lastTaken = clock()
        // 32-bit float, stereo interleaved, at 48 kHz
        var asbd = AudioStreamBasicDescription(mSampleRate: Soundscape.rate, mFormatID: kAudioFormatLinearPCM,
                                               mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked,
                                               mBytesPerPacket: 8, mFramesPerPacket: 1, mBytesPerFrame: 8, mChannelsPerFrame: 2,
                                               mBitsPerChannel: 32, mReserved: 0)
        var f: CMAudioFormatDescription?
        guard CMAudioFormatDescriptionCreate(allocator: nil, asbd: &asbd, layoutSize: 0, layout: nil, magicCookieSize: 0, magicCookie: nil,
                                             extensions: nil, formatDescriptionOut: &f) == noErr, let f else { return nil }
        format = f
    }

    var appended: Int { lock.lock(); defer { lock.unlock() }; return taken }
    var idleSeconds: Double { let now = clock(); lock.lock(); defer { lock.unlock() }; return now - lastTaken }
    var failure: String? { lock.lock(); defer { lock.unlock() }; return failed }
    var ended: Bool { lock.lock(); defer { lock.unlock() }; return isEnded }
    func stop() { lock.lock(); stopped = true; lock.unlock() }
    private var isStopped: Bool { lock.lock(); defer { lock.unlock() }; return stopped }

    /// Each scene's levels as made: read once the pull has ended.
    func report() -> [Soundscape.SceneReport] { sound.report() }

    private func end(_ failure: String?) {
        guard !over else { return }
        over = true
        if failure == nil { sink?.markSoundFinished() }
        lock.lock(); failed = failure; isEnded = true; lock.unlock()
        done.signal()
    }

    /// The input's pull (on its queue).
    func more() {
        while !over, let sink, sink.isReadyForMoreSound {
            if isStopped { over = true; return }
            if sound.position >= sound.sampleCount { end(nil); return }
            let at = sound.position
            guard let b = buffer(sound.next(chunk), at: at) else { end("no sound buffer"); return }
            guard sink.appendSound(b) else { end(sink.failure ?? "the sound at \(at) wasn't taken"); return }
            let now = clock()
            lock.lock(); taken = sound.position; lastTaken = now; lock.unlock()
        }
    }

    /// Interleaved stereo samples as a sample buffer starting at sample `at` of the video.
    func buffer(_ samples: [Float], at: Int) -> CMSampleBuffer? {
        let frames = samples.count / 2, bytes = samples.count * 4
        guard frames > 0 else { return nil }
        var block: CMBlockBuffer?
        guard CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: bytes, blockAllocator: nil,
                                                 customBlockSource: nil, offsetToData: 0, dataLength: bytes,
                                                 flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &block) == noErr,
              let block else { return nil }
        let copied = samples.withUnsafeBytes { CMBlockBufferReplaceDataBytes(with: $0.baseAddress!, blockBuffer: block, offsetIntoDestination: 0, dataLength: bytes) }
        guard copied == noErr else { return nil }
        var sb: CMSampleBuffer?
        guard CMAudioSampleBufferCreateReadyWithPacketDescriptions(allocator: nil, dataBuffer: block, formatDescription: format,
                                                                   sampleCount: frames,
                                                                   presentationTimeStamp: CMTime(value: CMTimeValue(at), timescale: CMTimeScale(Soundscape.rate)),
                                                                   packetDescriptions: nil, sampleBufferOut: &sb) == noErr else { return nil }
        return sb
    }
}
